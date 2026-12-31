from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app import routes_portfolio
from app.models import (
    ArtistProfile,
    ArtistProfileVisibility,
    HirerProfile,
    PortfolioItem,
    PhotoVerification,
    UploadedMedia,
    User,
    UserProfilePhoto,
)


def test_profile_photo_is_owner_managed_and_public_only_for_visible_artist(tmp_path, monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    artist = User(
        full_name="Photo Artist",
        email="photo-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    hirer = User(
        full_name="Photo Hirer",
        email="photo-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    db.add_all([artist, hirer])
    db.commit()
    db.refresh(artist)
    db.refresh(hirer)
    db.add_all([
        ArtistProfile(user_id=artist.id, category="Actor", city="Ayodhya"),
        HirerProfile(user_id=hirer.id),
    ])
    media = UploadedMedia(
        owner_user_id=artist.id,
        storage_name="profile-photo-test.jpg",
        mime_type="image/jpeg",
    )
    video_media = UploadedMedia(
        owner_user_id=artist.id,
        storage_name="profile-video-test.mp4",
        mime_type="video/mp4",
    )
    db.add_all([media, video_media])
    db.commit()
    db.refresh(media)
    monkeypatch.setattr(routes_portfolio, "PRIVATE_UPLOAD_DIR", tmp_path)
    from app.media_storage import LocalMediaStorage
    monkeypatch.setattr(
        routes_portfolio, "get_media_storage",
        lambda: LocalMediaStorage(routes_portfolio.PRIVATE_UPLOAD_DIR),
    )
    (tmp_path / media.storage_name).write_bytes(b"test-image-bytes")
    db.add_all([
        UserProfilePhoto(user_id=artist.id, uploaded_media_id=media.id),
        PortfolioItem(
            artist_user_id=artist.id,
            title="Public work",
            media_type="photo",
            media_url=f"http://testserver/api/v1/portfolio/uploads/{media.id}",
            is_public=True,
        ),
        PhotoVerification(
            user_id=artist.id,
            profile_photo_url="https://cdn.example.test/profile.jpg",
            selfie_url="https://cdn.example.test/selfie.jpg",
            status="approved",
        ),
    ])
    db.commit()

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
            mine = client.get("/api/v1/profile/me")
            assert mine.status_code == 200
            assert mine.json()["user"]["profile_photo_url"] == (
                f"/api/v1/portfolio/uploads/{media.id}"
            )
            assert mine.json()["user"]["is_verified"] is True

            # Video uploads must never be accepted as profile photos.
            invalid_video_photo = client.put(
                "/api/v1/profile/photo", json={"upload_id": video_media.id}
            )
            assert invalid_video_photo.status_code == 422

            # A different account cannot attach another user's uploaded image.
            current["user"] = hirer
            forbidden = client.put(
                "/api/v1/profile/photo", json={"upload_id": media.id}
            )
            assert forbidden.status_code == 404

            # The photo can be fetched by a hirer only while the artist is public.
            public_photo = client.get(f"/api/v1/portfolio/uploads/{media.id}")
            assert public_photo.status_code == 200
            assert public_photo.content == b"test-image-bytes"

            current["user"] = artist
            private = client.put(
                "/api/v1/profile/artist/visibility", json={"is_public": False}
            )
            assert private.status_code == 200
            current["user"] = hirer
            hidden_photo = client.get(f"/api/v1/portfolio/uploads/{media.id}")
            assert hidden_photo.status_code == 404

            # Changing the profile photo removes the old approval badge.
            second_media = UploadedMedia(
                owner_user_id=artist.id,
                storage_name="replacement-photo.jpg",
                mime_type="image/jpeg",
            )
            db.add(second_media)
            db.commit()
            db.refresh(second_media)
            (tmp_path / second_media.storage_name).write_bytes(b"replacement")
            current["user"] = artist
            changed = client.put(
                "/api/v1/profile/photo", json={"upload_id": second_media.id}
            )
            assert changed.status_code == 200
            refreshed = client.get("/api/v1/profile/me")
            assert refreshed.json()["user"]["is_verified"] is False
            verification = db.query(PhotoVerification).filter_by(user_id=artist.id).one()
            assert verification.status == "rejected"
            assert "Profile photo changed" in verification.review_note
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
