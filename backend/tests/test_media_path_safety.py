"""Security regression tests for local private media path resolution."""
from pathlib import Path

import pytest

from app import routes_portfolio


def test_safe_media_path_resolves_file_inside_private_storage(monkeypatch, tmp_path):
    storage = tmp_path / "private"
    storage.mkdir()
    monkeypatch.setattr(routes_portfolio, "PRIVATE_UPLOAD_DIR", storage)

    result = routes_portfolio._safe_media_path("image-123.jpg")

    assert result == storage / "image-123.jpg"
    assert result.parent == storage


@pytest.mark.parametrize(
    "storage_name",
    ["../outside.jpg", "/etc/passwd", "nested/image.jpg", ".", "..", ""],
)
def test_safe_media_path_rejects_path_traversal(monkeypatch, tmp_path, storage_name):
    storage = tmp_path / "private"
    storage.mkdir()
    monkeypatch.setattr(routes_portfolio, "PRIVATE_UPLOAD_DIR", storage)

    with pytest.raises(ValueError):
        routes_portfolio._safe_media_path(storage_name)


def test_safe_media_path_rejects_symlink(monkeypatch, tmp_path):
    storage = tmp_path / "private"
    storage.mkdir()
    outside = tmp_path / "outside.jpg"
    outside.write_bytes(b"not private")
    (storage / "linked.jpg").symlink_to(outside)
    monkeypatch.setattr(routes_portfolio, "PRIVATE_UPLOAD_DIR", storage)

    with pytest.raises(ValueError):
        routes_portfolio._safe_media_path("linked.jpg")
