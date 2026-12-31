from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import PhotoVerification, UploadedMedia, User


def test_photo_verification_requires_two_owned_app_uploads():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    artist = User(
        full_name="Verification Artist",
        email="verification-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    other_artist = User(
        full_name="Other Artist",
        email="other-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([artist, other_artist])
    db.commit()
    db.refresh(artist)
    db.refresh(other_artist)

    profile_upload = UploadedMedia(
        owner_user_id=artist.id,
        storage_name="profile-upload.jpg",
        mime_type="image/jpeg",
    )
    selfie_upload = UploadedMedia(
        owner_user_id=artist.id,
        storage_name="selfie-upload.jpg",
        mime_type="image/jpeg",
    )
    foreign_upload = UploadedMedia(
        owner_user_id=other_artist.id,
        storage_name="foreign-upload.jpg",
        mime_type="image/jpeg",
    )
    video_upload = UploadedMedia(
        owner_user_id=artist.id,
        storage_name="verification-video.mp4",
        mime_type="video/mp4",
    )
    db.add_all([profile_upload, selfie_upload, foreign_upload, video_upload])
    db.commit()
    db.refresh(profile_upload)
    db.refresh(selfie_upload)
    db.refresh(foreign_upload)

    current = {"user": artist}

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
            base = "http://testserver/api/v1/portfolio/uploads/"
            valid_payload = {
                "profile_photo_url": f"{base}{profile_upload.id}",
                "selfie_url": f"{base}{selfie_upload.id}",
            }
            accepted = client.post("/api/v1/photo-verification", json=valid_payload)
            assert accepted.status_code == 201
            stored = db.query(PhotoVerification).filter_by(user_id=artist.id).one()
            assert stored.profile_photo_url == valid_payload["profile_photo_url"]
            assert stored.selfie_url == valid_payload["selfie_url"]

            video_as_profile = client.post(
                "/api/v1/photo-verification",
                json={
                    "profile_photo_url": f"{base}{video_upload.id}",
                    "selfie_url": valid_payload["selfie_url"],
                },
            )
            assert video_as_profile.status_code == 422

            video_as_selfie = client.post(
                "/api/v1/photo-verification",
                json={
                    "profile_photo_url": valid_payload["profile_photo_url"],
                    "selfie_url": f"{base}{video_upload.id}",
                },
            )
            assert video_as_selfie.status_code == 422

            external = client.post(
                "/api/v1/photo-verification",
                json={
                    "profile_photo_url": "https://attacker.example/api/v1/portfolio/uploads/1",
                    "selfie_url": valid_payload["selfie_url"],
                },
            )
            assert external.status_code == 422

            foreign = client.post(
                "/api/v1/photo-verification",
                json={
                    "profile_photo_url": valid_payload["profile_photo_url"],
                    "selfie_url": f"{base}{foreign_upload.id}",
                },
            )
            assert foreign.status_code == 422

            duplicate = client.post(
                "/api/v1/photo-verification",
                json={
                    "profile_photo_url": valid_payload["profile_photo_url"],
                    "selfie_url": valid_payload["profile_photo_url"],
                },
            )
            assert duplicate.status_code == 422
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
