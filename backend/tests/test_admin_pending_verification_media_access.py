from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app import routes_portfolio
from app.models import PhotoVerification, UploadedMedia, User


def test_only_allowlisted_admin_can_view_pending_verification_media(tmp_path, monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    artist = User(
        full_name="Media Owner",
        email="media-owner@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    admin = User(
        full_name="Moderation Admin",
        email="moderation-admin@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    member = User(
        full_name="Ordinary Hirer",
        email="ordinary-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    db.add_all([artist, admin, member])
    db.commit()
    for user in (artist, admin, member):
        db.refresh(user)

    media = UploadedMedia(
        owner_user_id=artist.id,
        storage_name="pending-verification.jpg",
        mime_type="image/jpeg",
    )
    db.add(media)
    db.commit()
    db.refresh(media)
    db.add(
        PhotoVerification(
            user_id=artist.id,
            profile_photo_url=f"http://testserver/api/v1/portfolio/uploads/{media.id}",
            selfie_url=f"http://testserver/api/v1/portfolio/uploads/{media.id + 1}",
            status="pending",
        )
    )
    db.commit()
    monkeypatch.setenv("ADMIN_USER_IDS", str(admin.id))
    monkeypatch.setattr(routes_portfolio, "PRIVATE_UPLOAD_DIR", tmp_path)
    from app.media_storage import LocalMediaStorage
    monkeypatch.setattr(
        routes_portfolio, "get_media_storage",
        lambda: LocalMediaStorage(routes_portfolio.PRIVATE_UPLOAD_DIR),
    )
    (tmp_path / media.storage_name).write_bytes(b"private-verification-image")
    current = {"user": admin}

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: current["user"]
    try:
        with TestClient(app) as client:
            admin_response = client.get(
                f"/api/v1/portfolio/uploads/{media.id}"
            )
            assert admin_response.status_code == 200
            assert admin_response.content == b"private-verification-image"

            current["user"] = member
            hidden_from_member = client.get(
                f"/api/v1/portfolio/uploads/{media.id}"
            )
            assert hidden_from_member.status_code == 404
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
