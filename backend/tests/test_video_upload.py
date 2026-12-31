from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app import routes_portfolio
from app.media_storage import LocalMediaStorage
from app.models import PortfolioItem, User


def test_artist_can_upload_private_video_and_hirer_can_stream_public_showreel(tmp_path, monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    artist = User(
        full_name="Video Artist",
        email="video-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    hirer = User(
        full_name="Video Hirer",
        email="video-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    db.add_all([artist, hirer])
    db.commit()
    db.refresh(artist)
    db.refresh(hirer)

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    storage = LocalMediaStorage(tmp_path / "private")
    monkeypatch.setattr(routes_portfolio, "get_media_storage", lambda: storage)
    current_user = {"value": artist}
    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: current_user["value"]

    # Minimal ISO-BMFF/MP4 ftyp header followed by test payload bytes.
    video_bytes = b"\x00\x00\x00\x18ftypisom" + b"jarvis-video-content"
    try:
        with TestClient(app) as client:
            uploaded = client.post(
                "/api/v1/portfolio/upload-video",
                files={"file": ("showreel.mp4", video_bytes, "video/mp4")},
            )
            assert uploaded.status_code == 201
            payload = uploaded.json()
            assert payload["mime_type"] == "video/mp4"
            assert payload["max_size_bytes"] == 100 * 1024 * 1024

            db_item = PortfolioItem(
                artist_user_id=artist.id,
                title="My showreel",
                media_type="showreel",
                media_url=payload["media_url"],
                description="Test showreel",
                is_public=True,
            )
            db.add(db_item)
            db.commit()

            current_user["value"] = hirer
            streamed = client.get(
                f"/api/v1/portfolio/uploads/{payload['upload_id']}",
                headers={"Range": "bytes=0-11"},
            )
            assert streamed.status_code == 206
            assert streamed.content == video_bytes[:12]
            assert streamed.headers["content-range"] == f"bytes 0-11/{len(video_bytes)}"
            assert streamed.headers["accept-ranges"] == "bytes"

    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_video_upload_rejects_invalid_signature(tmp_path, monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    artist = User(
        full_name="Video Artist",
        email="invalid-video-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add(artist)
    db.commit()
    db.refresh(artist)

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    monkeypatch.setattr(
        routes_portfolio, "get_media_storage",
        lambda: LocalMediaStorage(tmp_path / "private"),
    )
    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: artist
    try:
        with TestClient(app) as client:
            response = client.post(
                "/api/v1/portfolio/upload-video",
                files={"file": ("fake.mp4", b"not-a-real-video", "video/mp4")},
            )
            assert response.status_code == 415
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_only_artists_can_upload_portfolio_video():
    app.dependency_overrides[get_current_user] = lambda: User(
        full_name="Hirer",
        email="hirer-video@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    try:
        with TestClient(app) as client:
            response = client.post(
                "/api/v1/portfolio/upload-video",
                files={"file": ("showreel.mp4", b"\x00\x00\x00\x18ftypisom", "video/mp4")},
            )
            assert response.status_code == 403
    finally:
        app.dependency_overrides.clear()



def test_video_upload_rejects_unsupported_declared_format(tmp_path, monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    artist = User(
        full_name="Unsupported Format Artist",
        email="unsupported-video@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    with testing_session() as setup_db:
        setup_db.add(artist)
        setup_db.commit()
        setup_db.refresh(artist)

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    monkeypatch.setattr(
        routes_portfolio,
        "get_media_storage",
        lambda: LocalMediaStorage(tmp_path / "private"),
    )
    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: artist
    valid_mp4_header = bytes.fromhex("000000186674797069736f6d") + b"test-payload"
    try:
        with TestClient(app) as client:
            response = client.post(
                "/api/v1/portfolio/upload-video",
                files={"file": ("showreel.avi", valid_mp4_header, "video/x-msvideo")},
            )
            assert response.status_code == 415
            assert "MP4, MOV, or WebM" in response.json()["detail"]
    finally:
        app.dependency_overrides.clear()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_video_upload_rejects_invalid_webm_signature(tmp_path, monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    artist = User(
        full_name="Invalid WebM Artist",
        email="invalid-webm@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    with testing_session() as setup_db:
        setup_db.add(artist)
        setup_db.commit()
        setup_db.refresh(artist)

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    monkeypatch.setattr(
        routes_portfolio,
        "get_media_storage",
        lambda: LocalMediaStorage(tmp_path / "private"),
    )
    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: artist
    try:
        with TestClient(app) as client:
            response = client.post(
                "/api/v1/portfolio/upload-video",
                files={"file": ("fake.webm", b"not-an-ebml-container", "video/webm")},
            )
            assert response.status_code == 415
    finally:
        app.dependency_overrides.clear()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_video_upload_rejects_payload_over_configured_limit(tmp_path, monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    artist = User(
        full_name="Oversized Video Artist",
        email="oversized-video@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    with testing_session() as setup_db:
        setup_db.add(artist)
        setup_db.commit()
        setup_db.refresh(artist)

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    monkeypatch.setattr(routes_portfolio, "MAX_VIDEO_BYTES", 32)
    monkeypatch.setattr(
        routes_portfolio,
        "get_media_storage",
        lambda: LocalMediaStorage(tmp_path / "private"),
    )
    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: artist
    try:
        with TestClient(app) as client:
            response = client.post(
                "/api/v1/portfolio/upload-video",
                files={"file": ("oversized.mp4", b"x" * 33, "video/mp4")},
            )
            assert response.status_code == 413
            assert response.json()["detail"] == "Video exceeds the 100 MB limit."
            assert not list((tmp_path / "private").glob("*"))
    finally:
        app.dependency_overrides.clear()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_video_upload_rejects_empty_payload(tmp_path, monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    artist = User(
        full_name="Empty Video Artist",
        email="empty-video@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    with testing_session() as setup_db:
        setup_db.add(artist)
        setup_db.commit()
        setup_db.refresh(artist)

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    monkeypatch.setattr(
        routes_portfolio,
        "get_media_storage",
        lambda: LocalMediaStorage(tmp_path / "private"),
    )
    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: artist
    try:
        with TestClient(app) as client:
            response = client.post(
                "/api/v1/portfolio/upload-video",
                files={"file": ("empty.mp4", b"", "video/mp4")},
            )
            assert response.status_code == 400
            assert response.json()["detail"] == "The uploaded video is empty."
    finally:
        app.dependency_overrides.clear()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
