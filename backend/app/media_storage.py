"""Private media storage backends.

Local storage is for development only. Render production uploads fail closed until
an S3-compatible private bucket is configured. Cloudflare R2 works through the
S3-compatible endpoint without exposing bucket objects publicly.
"""
from __future__ import annotations

import os
from functools import lru_cache
from pathlib import Path
from typing import Any


class MediaStorageError(RuntimeError):
    """A storage operation failed or production storage is not configured."""


def _validate_name(name: str) -> str:
    if not name or name in {".", ".."} or Path(name).name != name or "/" in name or "\\" in name:
        raise ValueError("Invalid media object name.")
    return name


class LocalMediaStorage:
    def __init__(self, root: Path, writes_enabled: bool = True):
        self.root = root.expanduser().resolve()
        self.writes_enabled = writes_enabled

    def _path(self, name: str, quarantine: bool = False) -> Path:
        name = _validate_name(name)
        directory = self.root / "quarantine" if quarantine else self.root
        directory.mkdir(mode=0o700, parents=True, exist_ok=True)
        expected_directory = self.root / "quarantine" if quarantine else self.root
        path = directory / name
        if directory.is_symlink() or directory.resolve() != expected_directory.resolve() or path.is_symlink():
            raise ValueError("Unsafe media path.")
        return path

    def save(self, name: str, data: bytes, content_type: str, quarantine: bool = False) -> None:
        if not self.writes_enabled:
            raise MediaStorageError("Persistent media storage is not configured on this host.")
        path = self._path(name, quarantine)
        path.write_bytes(data)
        path.chmod(0o600)

    def read(self, name: str, quarantine: bool = False) -> bytes:
        path = self._path(name, quarantine)
        if not path.is_file():
            raise FileNotFoundError(name)
        return path.read_bytes()

    def size(self, name: str, quarantine: bool = False) -> int:
        path = self._path(name, quarantine)
        if not path.is_file():
            raise FileNotFoundError(name)
        return path.stat().st_size

    def read_range(self, name: str, start: int, end: int, quarantine: bool = False) -> bytes:
        path = self._path(name, quarantine)
        if not path.is_file():
            raise FileNotFoundError(name)
        with path.open("rb") as media_file:
            media_file.seek(start)
            return media_file.read(end - start + 1)

    def exists(self, name: str, quarantine: bool = False) -> bool:
        return self._path(name, quarantine).is_file()

    def delete(self, name: str, quarantine: bool = False) -> None:
        self._path(name, quarantine).unlink(missing_ok=True)

    def promote(self, name: str) -> None:
        if not self.writes_enabled:
            raise MediaStorageError("Persistent media storage is not configured on this host.")
        source = self._path(name, quarantine=True)
        destination = self._path(name)
        if not source.is_file():
            raise FileNotFoundError(name)
        os.replace(source, destination)

    def restore(self, name: str) -> None:
        if not self.writes_enabled:
            raise MediaStorageError("Persistent media storage is not configured on this host.")
        source = self._path(name)
        destination = self._path(name, quarantine=True)
        if source.is_file():
            os.replace(source, destination)


class S3MediaStorage:
    def __init__(self, client: Any, bucket: str, prefix: str = "jarvis-media"):
        self.client = client
        self.bucket = bucket
        self.prefix = prefix.strip("/")

    def _key(self, name: str, quarantine: bool = False) -> str:
        name = _validate_name(name)
        parts = [part for part in (self.prefix, "quarantine" if quarantine else "", name) if part]
        return "/".join(parts)

    def save(self, name: str, data: bytes, content_type: str, quarantine: bool = False) -> None:
        key = self._key(name, quarantine)
        try:
            self.client.put_object(
                Bucket=self.bucket,
                Key=key,
                Body=data,
                ContentType=content_type,
            )
        except Exception as exc:
            raise MediaStorageError("Could not save private media object.") from exc

    def read(self, name: str, quarantine: bool = False) -> bytes:
        key = self._key(name, quarantine)
        try:
            result = self.client.get_object(Bucket=self.bucket, Key=key)
            body = result["Body"]
            try:
                return body.read()
            finally:
                body.close()
        except Exception as exc:
            response = getattr(exc, "response", {})
            code = str(response.get("Error", {}).get("Code", ""))
            if code in {"NoSuchKey", "404", "NotFound"}:
                raise FileNotFoundError(name) from exc
            raise MediaStorageError("Could not read private media object.") from exc

    def size(self, name: str, quarantine: bool = False) -> int:
        key = self._key(name, quarantine)
        try:
            return int(self.client.head_object(Bucket=self.bucket, Key=key)["ContentLength"])
        except Exception as exc:
            response = getattr(exc, "response", {})
            code = str(response.get("Error", {}).get("Code", ""))
            if code in {"NoSuchKey", "404", "NotFound"}:
                raise FileNotFoundError(name) from exc
            raise MediaStorageError("Could not inspect private media object.") from exc

    def read_range(self, name: str, start: int, end: int, quarantine: bool = False) -> bytes:
        key = self._key(name, quarantine)
        try:
            result = self.client.get_object(
                Bucket=self.bucket, Key=key, Range=f"bytes={start}-{end}"
            )
            body = result["Body"]
            try:
                return body.read()
            finally:
                body.close()
        except Exception as exc:
            response = getattr(exc, "response", {})
            code = str(response.get("Error", {}).get("Code", ""))
            if code in {"NoSuchKey", "404", "NotFound"}:
                raise FileNotFoundError(name) from exc
            raise MediaStorageError("Could not read private media range.") from exc

    def exists(self, name: str, quarantine: bool = False) -> bool:
        key = self._key(name, quarantine)
        try:
            self.client.head_object(Bucket=self.bucket, Key=key)
            return True
        except Exception as exc:
            response = getattr(exc, "response", {})
            code = str(response.get("Error", {}).get("Code", ""))
            if code in {"NoSuchKey", "404", "NotFound"}:
                return False
            raise MediaStorageError("Could not check private media object.") from exc

    def delete(self, name: str, quarantine: bool = False) -> None:
        key = self._key(name, quarantine)
        try:
            self.client.delete_object(Bucket=self.bucket, Key=key)
        except Exception as exc:
            raise MediaStorageError("Could not delete private media object.") from exc

    def promote(self, name: str) -> None:
        source = self._key(name, quarantine=True)
        destination = self._key(name)
        try:
            self.client.copy_object(
                Bucket=self.bucket,
                Key=destination,
                CopySource={"Bucket": self.bucket, "Key": source},
                MetadataDirective="COPY",
            )
            self.client.delete_object(Bucket=self.bucket, Key=source)
        except Exception as exc:
            raise MediaStorageError("Could not approve quarantined media object.") from exc

    def restore(self, name: str) -> None:
        source = self._key(name)
        destination = self._key(name, quarantine=True)
        try:
            self.client.copy_object(
                Bucket=self.bucket,
                Key=destination,
                CopySource={"Bucket": self.bucket, "Key": source},
                MetadataDirective="COPY",
            )
            self.client.delete_object(Bucket=self.bucket, Key=source)
        except Exception as exc:
            raise MediaStorageError("Could not restore quarantined media object.") from exc


@lru_cache(maxsize=1)
def get_media_storage():
    backend = os.getenv("MEDIA_STORAGE_BACKEND", "local").strip().lower()
    if backend == "local":
        is_render = bool(os.getenv("RENDER") or os.getenv("RENDER_SERVICE_ID"))
        root = Path(os.getenv(
            "UPLOAD_STORAGE_DIR",
            str(Path(__file__).resolve().parent.parent / "private_uploads"),
        ))
        return LocalMediaStorage(root, writes_enabled=not is_render)
    if backend != "s3":
        raise MediaStorageError("MEDIA_STORAGE_BACKEND must be 'local' or 's3'.")

    bucket = os.getenv("MEDIA_STORAGE_BUCKET", "").strip()
    endpoint = os.getenv("MEDIA_STORAGE_ENDPOINT_URL", "").strip()
    access_key = os.getenv("MEDIA_STORAGE_ACCESS_KEY_ID", "").strip()
    secret_key = os.getenv("MEDIA_STORAGE_SECRET_ACCESS_KEY", "").strip()
    region = os.getenv("MEDIA_STORAGE_REGION", "auto").strip()
    if not all((bucket, endpoint, access_key, secret_key)) or not endpoint.startswith("https://"):
        raise MediaStorageError("Private object storage is not fully configured.")

    try:
        import boto3
        from botocore.config import Config
        client = boto3.client(
            "s3",
            endpoint_url=endpoint,
            region_name=region,
            aws_access_key_id=access_key,
            aws_secret_access_key=secret_key,
            config=Config(signature_version="s3v4", s3={"addressing_style": "path"}),
        )
    except Exception as exc:
        raise MediaStorageError("Could not initialize private object storage.") from exc
    return S3MediaStorage(client, bucket, os.getenv("MEDIA_STORAGE_PREFIX", "jarvis-media"))
