"""Tests for private local and S3-compatible media storage."""
from io import BytesIO

import pytest

from app.media_storage import LocalMediaStorage, S3MediaStorage


def test_local_storage_round_trip_and_quarantine_promotion(tmp_path):
    storage = LocalMediaStorage(tmp_path / "private")
    storage.save("photo.jpg", b"image", "image/jpeg", quarantine=True)
    assert storage.read("photo.jpg", quarantine=True) == b"image"
    storage.promote("photo.jpg")
    assert storage.read("photo.jpg") == b"image"
    assert not storage.exists("photo.jpg", quarantine=True)


def test_local_storage_rejects_traversal(tmp_path):
    storage = LocalMediaStorage(tmp_path / "private")
    with pytest.raises(ValueError):
        storage.save("../outside.jpg", b"x", "image/jpeg")


def test_local_storage_rejects_symlinked_quarantine_directory(tmp_path):
    root = tmp_path / "private"
    root.mkdir()
    outside = tmp_path / "outside"
    outside.mkdir()
    (root / "quarantine").symlink_to(outside, target_is_directory=True)
    storage = LocalMediaStorage(root)
    with pytest.raises(ValueError):
        storage.save("photo.jpg", b"x", "image/jpeg", quarantine=True)


def test_local_storage_fails_closed_when_host_has_no_persistent_disk(tmp_path):
    storage = LocalMediaStorage(tmp_path / "private", writes_enabled=False)
    with pytest.raises(RuntimeError):
        storage.save("photo.jpg", b"x", "image/jpeg")


class FakeNotFound(Exception):
    response = {"Error": {"Code": "404"}}


class FakeS3:
    def __init__(self):
        self.objects = {}
        self.calls = []

    def put_object(self, **kwargs):
        self.calls.append(("put", kwargs))
        self.objects[(kwargs["Bucket"], kwargs["Key"])] = kwargs["Body"]

    def get_object(self, **kwargs):
        self.calls.append(("get", kwargs))
        key = (kwargs["Bucket"], kwargs["Key"])
        if key not in self.objects:
            raise FakeNotFound()
        data = self.objects[key]
        byte_range = kwargs.get("Range")
        if byte_range:
            bounds = byte_range.removeprefix("bytes=").split("-", 1)
            data = data[int(bounds[0]):int(bounds[1]) + 1]
        return {"Body": BytesIO(data)}

    def head_object(self, **kwargs):
        key = (kwargs["Bucket"], kwargs["Key"])
        if key not in self.objects:
            raise FakeNotFound()
        return {"ContentLength": len(self.objects[key])}

    def delete_object(self, **kwargs):
        self.objects.pop((kwargs["Bucket"], kwargs["Key"]), None)

    def copy_object(self, **kwargs):
        source = kwargs["CopySource"]
        self.objects[(kwargs["Bucket"], kwargs["Key"])] = self.objects[
            (source["Bucket"], source["Key"])
        ]


def test_s3_storage_keeps_objects_private_and_promotes_quarantine():
    client = FakeS3()
    storage = S3MediaStorage(client, "private-bucket", "jarvis")
    storage.save("photo.jpg", b"image", "image/jpeg", quarantine=True)
    put = next(call[1] for call in client.calls if call[0] == "put")
    assert put["Key"] == "jarvis/quarantine/photo.jpg"

    storage.promote("photo.jpg")
    assert storage.read("photo.jpg") == b"image"
    assert not storage.exists("photo.jpg", quarantine=True)


def test_s3_storage_rejects_traversal():
    storage = S3MediaStorage(FakeS3(), "private-bucket")
    with pytest.raises(ValueError):
        storage.read("../secret")


def test_render_local_backend_is_read_only(monkeypatch, tmp_path):
    from app.media_storage import get_media_storage

    monkeypatch.setenv("RENDER", "true")
    monkeypatch.setenv("MEDIA_STORAGE_BACKEND", "local")
    monkeypatch.setenv("UPLOAD_STORAGE_DIR", str(tmp_path / "uploads"))
    get_media_storage.cache_clear()
    try:
        storage = get_media_storage()
        assert storage.writes_enabled is False
        with pytest.raises(RuntimeError):
            storage.save("new.jpg", b"x", "image/jpeg")
    finally:
        get_media_storage.cache_clear()


def test_s3_backend_requires_all_private_credentials(monkeypatch):
    from app.media_storage import MediaStorageError, get_media_storage

    monkeypatch.setenv("MEDIA_STORAGE_BACKEND", "s3")
    for key in (
        "MEDIA_STORAGE_BUCKET", "MEDIA_STORAGE_ENDPOINT_URL",
        "MEDIA_STORAGE_ACCESS_KEY_ID", "MEDIA_STORAGE_SECRET_ACCESS_KEY",
    ):
        monkeypatch.delenv(key, raising=False)
    get_media_storage.cache_clear()
    try:
        with pytest.raises(MediaStorageError):
            get_media_storage()
    finally:
        get_media_storage.cache_clear()



def test_s3_storage_supports_size_and_byte_range_reads():
    client = FakeS3()
    storage = S3MediaStorage(client, "private-bucket", "jarvis")
    storage.save("showreel.mp4", b"0123456789", "video/mp4")

    assert storage.size("showreel.mp4") == 10
    assert storage.read_range("showreel.mp4", 2, 5) == b"2345"
    range_call = next(
        call[1] for call in client.calls
        if call[0] == "get" and "Range" in call[1]
    )
    assert range_call["Range"] == "bytes=2-5"


def test_s3_storage_reports_missing_object_for_size_and_range():
    storage = S3MediaStorage(FakeS3(), "private-bucket")
    with pytest.raises(FileNotFoundError):
        storage.size("missing.mp4")
    with pytest.raises(FileNotFoundError):
        storage.read_range("missing.mp4", 0, 10)
