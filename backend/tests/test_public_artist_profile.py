from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import (
    ArtistProfile,
    ArtistProfileBio,
    ArtistProfileDetails,
    PortfolioItem,
    User,
)


def test_hirer_can_view_only_public_artist_profile_and_portfolio():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    artist = User(
        full_name="Public Artist",
        email="public-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    hirer = User(
        full_name="Profile Hirer",
        email="profile-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    hidden_artist = User(
        full_name="Hidden Artist",
        email="hidden-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    inactive_artist = User(
        full_name="Inactive Artist",
        email="inactive-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=False,
    )
    db.add_all([artist, hirer, hidden_artist, inactive_artist])
    db.commit()
    for row in (artist, hirer, hidden_artist, inactive_artist):
        db.refresh(row)

    db.add_all([
        ArtistProfile(user_id=artist.id, category="Actor", city="Ayodhya"),
        ArtistProfileDetails(
            artist_user_id=artist.id,
            experience_years=7,
            skills="Acting, Voice-over",
        ),
        ArtistProfileBio(
            artist_user_id=artist.id,
            bio="Theatre and screen actor.",
            languages="Hindi, English",
        ),
        PortfolioItem(
            artist_user_id=artist.id,
            title="Public headshot",
            media_type="photo",
            media_url="https://cdn.example.test/public.jpg",
            description="Approved public photo",
            is_public=True,
        ),
        PortfolioItem(
            artist_user_id=artist.id,
            title="Private audition",
            media_type="video",
            media_url="https://cdn.example.test/private.mp4",
            description="Private work",
            is_public=False,
        ),
    ])
    db.commit()
    current = {"user": hirer}

    def override_db():
        session = TestingSession()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: current["user"]
    try:
        with TestClient(app) as client:
            response = client.get(
                f"/api/v1/portfolio/public/artists/{artist.id}"
            )
            assert response.status_code == 200
            payload = response.json()
            assert payload["artist_name"] == "Public Artist"
            assert payload["category"] == "Actor"
            assert payload["city"] == "Ayodhya"
            assert payload["experience_years"] == 7
            assert payload["skills"] == "Acting, Voice-over"
            assert payload["bio"] == "Theatre and screen actor."
            assert payload["languages"] == "Hindi, English"
            assert [item["title"] for item in payload["portfolio"]] == [
                "Public headshot"
            ]
            assert "Private audition" not in str(payload)

            no_public_work = client.get(
                f"/api/v1/portfolio/public/artists/{hidden_artist.id}"
            )
            assert no_public_work.status_code == 404
            inactive = client.get(
                f"/api/v1/portfolio/public/artists/{inactive_artist.id}"
            )
            assert inactive.status_code == 404

            current["user"] = artist
            forbidden = client.get(
                f"/api/v1/portfolio/public/artists/{artist.id}"
            )
            assert forbidden.status_code == 403
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
