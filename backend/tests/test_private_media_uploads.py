"""Regression coverage for private portfolio media upload and access controls."""
from io import BytesIO
from pathlib import Path

from fastapi.testclient import TestClient
from PIL import Image
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import routes_portfolio
from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import UploadedMedia, User


def _png_bytes():
    image = BytesIO()
    Image.new("RGB", (24, 24), "white").save(image, format="PNG")
    return image.getvalue()


def test_valid_upload_is_private_and_only_owner_can_read(monkeypatch, tmp_path):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    owner = User(
        full_name="Media Owner",
        email="media-owner@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    other = User(
        full_name="Other Artist",
        email="media-other@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([owner, other])
    db.commit()
    db.refresh(owner)
    db.refresh(other)
    db.close()

    current_user = {"value": owner}

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: current_user["value"]
    private_dir = tmp_path / "private-media"
    monkeypatch.setattr(routes_portfolio, "PRIVATE_UPLOAD_DIR", private_dir)
    monkeypatch.setattr(routes_portfolio, "QUARANTINE_DIR", private_dir / "quarantine")
    monkeypatch.setattr(routes_portfolio, "scan_image_for_contact_data", lambda _data: [])

    try:
        with TestClient(app) as client:
            image_data = _png_bytes()
            uploaded = client.post(
                "/api/v1/portfolio/upload",
                files={"file": ("portfolio.png", image_data, "image/png")},
            )
            assert uploaded.status_code == 201
            payload = uploaded.json()
            assert payload["mime_type"] == "image/png"
            assert payload["max_size_bytes"] == routes_portfolio.MAX_IMAGE_BYTES

            with testing_session() as check_db:
                record = check_db.get(UploadedMedia, payload["upload_id"])
                assert record is not None
                assert record.owner_user_id == owner.id
                assert record.storage_name.endswith(".png")
                stored_path = private_dir / record.storage_name

            assert stored_path.is_file()
            assert stored_path.read_bytes() == image_data
            assert stored_path.stat().st_mode & 0o777 == 0o600

            owner_read = client.get(f"/api/v1/portfolio/uploads/{payload['upload_id']}")
            assert owner_read.status_code == 200
            assert owner_read.content == image_data
            assert owner_read.headers["cache-control"] == "private, no-store"
            assert owner_read.headers["x-content-type-options"] == "nosniff"

            current_user["value"] = other
            other_read = client.get(f"/api/v1/portfolio/uploads/{payload['upload_id']}")
            assert other_read.status_code == 404
    finally:
        app.dependency_overrides.clear()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_upload_rejects_empty_and_non_image_payloads(monkeypatch, tmp_path):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    artist = User(
        full_name="Upload Artist",
        email="upload-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add(artist)
    db.commit()
    db.refresh(artist)
    db.close()

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: artist
    private_dir = tmp_path / "private-media"
    monkeypatch.setattr(routes_portfolio, "PRIVATE_UPLOAD_DIR", private_dir)
    monkeypatch.setattr(routes_portfolio, "QUARANTINE_DIR", private_dir / "quarantine")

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
            assert not private_dir.exists()
    finally:
        app.dependency_overrides.clear()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_upload_rejects_files_over_size_limit(monkeypatch, tmp_path):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    artist = User(
        full_name="Large Upload Artist",
        email="large-upload-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add(artist)
    db.commit()
    db.refresh(artist)
    db.close()

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: artist
    private_dir = tmp_path / "private-media"
    monkeypatch.setattr(routes_portfolio, "PRIVATE_UPLOAD_DIR", private_dir)
    monkeypatch.setattr(routes_portfolio, "QUARANTINE_DIR", private_dir / "quarantine")

    try:
        with TestClient(app) as client:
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
            assert not private_dir.exists()
    finally:
        app.dependency_overrides.clear()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
