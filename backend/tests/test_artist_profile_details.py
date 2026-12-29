from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import ArtistProfileBio, PortfolioItem, User


def test_artist_can_save_and_read_profile_details_and_public_bio():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    artist = User(
        full_name="Skills Artist", email="skills-artist@example.test",
        password_hash="test-hash", role="artist", is_active=True,
    )
    hirer = User(
        full_name="Skills Hirer", email="skills-hirer@example.test",
        password_hash="test-hash", role="hirer", is_active=True,
    )
    db.add_all([artist, hirer])
    db.commit()
    db.refresh(artist)
    db.refresh(hirer)
    current = {"user": artist}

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
            initial = client.get("/api/v1/profile/artist/details")
            assert initial.status_code == 200
            assert initial.json() == {"experience_years": 0, "skills": None, "bio": None, "languages": None}

            saved = client.put("/api/v1/profile/artist/details", json={
                "experience_years": 7,
                "skills": "Acting, Voice-over, Dance",
                "bio": "Professional actor with theatre experience.",
                "languages": "Hindi, English, Awadhi",
            })
            assert saved.status_code == 200
            assert saved.json() == {
                "experience_years": 7,
                "skills": "Acting, Voice-over, Dance",
                "bio": "Professional actor with theatre experience.",
                "languages": "Hindi, English, Awadhi",
            }

            reread = client.get("/api/v1/profile/artist/details")
            assert reread.status_code == 200
            assert reread.json() == saved.json()

            invalid = client.put("/api/v1/profile/artist/details", json={
                "experience_years": 61,
                "skills": "Acting",
                "bio": "x" * 1501,
                "languages": "Hindi",
            })
            assert invalid.status_code == 422

            db.add(ArtistProfileBio(
                artist_user_id=artist.id,
                bio="Professional actor with theatre experience.",
                languages="Hindi, English, Awadhi",
            ))
            db.add(PortfolioItem(
                artist_user_id=artist.id,
                title="Theatre Portfolio",
                media_type="photo",
                media_url="https://example.test/portfolio.jpg",
                description="Stage performance",
                is_public=True,
            ))
            db.commit()
            current["user"] = hirer
            public_items = client.get("/api/v1/portfolio/public")
            assert public_items.status_code == 200
            assert public_items.json()[0]["bio"] == "Professional actor with theatre experience."
            assert public_items.json()[0]["languages"] == "Hindi, English, Awadhi"

            current["user"] = hirer
            forbidden = client.get("/api/v1/profile/artist/details")
            assert forbidden.status_code == 403
            forbidden_update = client.put("/api/v1/profile/artist/details", json={
                "experience_years": 2,
                "skills": "Singing",
            })
            assert forbidden_update.status_code == 403
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
