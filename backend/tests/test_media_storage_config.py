"""Regression tests for private upload storage configuration."""
import importlib
import os
from pathlib import Path

import pytest

from app import routes_portfolio


@pytest.fixture(autouse=True)
def restore_upload_storage_module():
    original = os.environ.get("UPLOAD_STORAGE_DIR")
    yield
    if original is None:
        os.environ.pop("UPLOAD_STORAGE_DIR", None)
    else:
        os.environ["UPLOAD_STORAGE_DIR"] = original
    importlib.reload(routes_portfolio)


def test_upload_storage_dir_uses_configured_absolute_path(monkeypatch, tmp_path):
    configured = tmp_path / "private-media"
    monkeypatch.setenv("UPLOAD_STORAGE_DIR", str(configured))

    module = importlib.reload(routes_portfolio)

    assert module.PRIVATE_UPLOAD_DIR == configured.resolve()
    assert module.QUARANTINE_DIR == configured.resolve() / "quarantine"
    assert module.PRIVATE_UPLOAD_DIR.is_absolute()


def test_upload_storage_dir_defaults_to_private_backend_directory(monkeypatch):
    monkeypatch.delenv("UPLOAD_STORAGE_DIR", raising=False)

    module = importlib.reload(routes_portfolio)
    expected = Path(module.__file__).resolve().parent.parent / "private_uploads"

    assert module.PRIVATE_UPLOAD_DIR == expected.resolve()
    assert module.QUARANTINE_DIR == expected.resolve() / "quarantine"


def test_upload_storage_path_does_not_create_directories_on_import(monkeypatch, tmp_path):
    configured = tmp_path / "not-created"
    monkeypatch.setenv("UPLOAD_STORAGE_DIR", str(configured))

    module = importlib.reload(routes_portfolio)

    assert module.PRIVATE_UPLOAD_DIR == configured.resolve()
    assert not configured.exists()


def _upload_test_client(tmp_path, monkeypatch):
    from io import BytesIO

    from fastapi.testclient import TestClient
    from PIL import Image
    from sqlalchemy import create_engine
    from sqlalchemy.orm import sessionmaker
    from sqlalchemy.pool import StaticPool

    from app.database import Base, get_db
    from app.dependencies import get_current_user
    from app.main import app
    from app.models import UploadedMedia, User

    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    owner = User(full_name="Upload Owner", email="upload-owner@example.test",
                 password_hash="test-hash", role="artist", is_active=True)
    other = User(full_name="Other Artist", email="other-artist@example.test",
                 password_hash="test-hash", role="artist", is_active=True)
    admin = User(full_name="Upload Admin", email="upload-admin@example.test",
                 password_hash="test-hash", role="admin", is_active=True)
    db.add_all([owner, other, admin])
    db.commit()
    db.refresh(owner)
    db.refresh(other)
    db.refresh(admin)

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    current_user = {"user": owner}
    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: current_user["user"]
    monkeypatch.setattr(routes_portfolio, "PRIVATE_UPLOAD_DIR", tmp_path / "private")
    monkeypatch.setattr(routes_portfolio, "QUARANTINE_DIR", tmp_path / "private" / "quarantine")
    from app.media_storage import LocalMediaStorage
    monkeypatch.setattr(
        routes_portfolio, "get_media_storage",
        lambda: LocalMediaStorage(routes_portfolio.PRIVATE_UPLOAD_DIR),
    )

    image = BytesIO()
    Image.new("RGB", (24, 24), "white").save(image, format="PNG")
    return app, TestClient, engine, db, current_user, other, image.getvalue(), UploadedMedia


def test_valid_upload_is_private_owner_scoped_and_stored_with_restricted_permissions(tmp_path, monkeypatch):
    from pathlib import Path

    app, TestClient, engine, db, current_user, other, image_bytes, UploadedMedia = (
        _upload_test_client(tmp_path, monkeypatch)
    )
    monkeypatch.setattr(routes_portfolio, "scan_image_for_contact_data", lambda _data: [])
    try:
        with TestClient(app) as client:
            response = client.post(
                "/api/v1/portfolio/upload",
                files={"file": ("portfolio.png", image_bytes, "image/png")},
            )
            assert response.status_code == 201
            payload = response.json()
            assert payload["mime_type"] == "image/png"
            assert payload["max_size_bytes"] == routes_portfolio.MAX_IMAGE_BYTES

            record = db.query(UploadedMedia).filter_by(id=payload["upload_id"]).one()
            stored_file = Path(routes_portfolio.PRIVATE_UPLOAD_DIR) / record.storage_name
            assert stored_file.is_file()
            assert stored_file.read_bytes() == image_bytes
            assert stored_file.stat().st_mode & 0o777 == 0o600

            own_read = client.get(f"/api/v1/portfolio/uploads/{record.id}")
            assert own_read.status_code == 200
            assert own_read.content == image_bytes

            current_user["user"] = other
            other_read = client.get(f"/api/v1/portfolio/uploads/{record.id}")
            assert other_read.status_code == 404
    finally:
        app.dependency_overrides.clear()
        db.close()
        from app.database import Base
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_upload_scan_failure_returns_503_without_persisting_file_or_record(tmp_path, monkeypatch):
    app, TestClient, engine, db, _current_user, _other, image_bytes, UploadedMedia = (
        _upload_test_client(tmp_path, monkeypatch)
    )

    def scanner_unavailable(_data):
        raise RuntimeError("scanner unavailable")

    monkeypatch.setattr(routes_portfolio, "scan_image_for_contact_data", scanner_unavailable)
    try:
        with TestClient(app) as client:
            response = client.post(
                "/api/v1/portfolio/upload",
                files={"file": ("portfolio.png", image_bytes, "image/png")},
            )
            assert response.status_code == 503
            assert db.query(UploadedMedia).count() == 0
            assert not routes_portfolio.PRIVATE_UPLOAD_DIR.exists()
            assert not routes_portfolio.QUARANTINE_DIR.exists()
    finally:
        app.dependency_overrides.clear()
        db.close()
        from app.database import Base
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_upload_rejects_empty_invalid_and_oversized_files(tmp_path, monkeypatch):
    app, TestClient, engine, db, _current_user, _other, _image_bytes, UploadedMedia = (
        _upload_test_client(tmp_path, monkeypatch)
    )
    try:
        with TestClient(app) as client:
            empty = client.post(
                "/api/v1/portfolio/upload",
                files={"file": ("empty.png", b"", "image/png")},
            )
            assert empty.status_code == 400

            invalid = client.post(
                "/api/v1/portfolio/upload",
                files={"file": ("not-an-image.png", b"plain text", "image/png")},
            )
            assert invalid.status_code == 415

            oversized = client.post(
                "/api/v1/portfolio/upload",
                files={
                    "file": (
                        "too-large.png",
                        b"x" * (routes_portfolio.MAX_IMAGE_BYTES + 1),
                        "image/png",
                    )
                },
            )
            assert oversized.status_code == 413

            assert db.query(UploadedMedia).count() == 0
            assert not routes_portfolio.PRIVATE_UPLOAD_DIR.exists()
    finally:
        app.dependency_overrides.clear()
        db.close()
        from app.database import Base
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
