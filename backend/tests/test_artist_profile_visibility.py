from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import ArtistProfileVisibility, PortfolioItem, User


def test_artist_can_control_public_profile_visibility():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    artist = User(
        full_name="Visibility Artist",
        email="visibility-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    hirer = User(
        full_name="Visibility Hirer",
        email="visibility-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    db.add_all([artist, hirer])
    db.commit()
    db.refresh(artist)
    db.refresh(hirer)
    db.add(PortfolioItem(
        artist_user_id=artist.id,
        title="Public headshot",
        media_type="photo",
        media_url="https://cdn.example.test/visibility.jpg",
        description="Public portfolio item",
        is_public=True,
    ))
    db.commit()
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
            default = client.get("/api/v1/profile/artist/visibility")
            assert default.status_code == 200
            assert default.json() == {"is_public": True}

            current["user"] = hirer
            visible_list = client.get("/api/v1/portfolio/public")
            assert visible_list.status_code == 200
            assert len(visible_list.json()) == 1

            current["user"] = artist
            hidden = client.put(
                "/api/v1/profile/artist/visibility",
                json={"is_public": False},
            )
            assert hidden.status_code == 200
            assert hidden.json() == {"is_public": False}

            current["user"] = hirer
            hidden_list = client.get("/api/v1/portfolio/public")
            assert hidden_list.status_code == 200
            assert hidden_list.json() == []
            hidden_profile = client.get(
                f"/api/v1/portfolio/public/artists/{artist.id}"
            )
            assert hidden_profile.status_code == 404

            current["user"] = artist
            restored = client.put(
                "/api/v1/profile/artist/visibility",
                json={"is_public": True},
            )
            assert restored.status_code == 200
            assert restored.json() == {"is_public": True}

            current["user"] = hirer
            visible_profile = client.get(
                f"/api/v1/portfolio/public/artists/{artist.id}"
            )
            assert visible_profile.status_code == 200

            current["user"] = hirer
            forbidden = client.put(
                "/api/v1/profile/artist/visibility",
                json={"is_public": False},
            )
            assert forbidden.status_code == 403
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
