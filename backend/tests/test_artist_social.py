from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import ArtistFollow, ArtistProfileVisibility, User


def test_artist_follow_unfollow_and_counts_are_idempotent():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    artist = User(
        full_name="Featured Artist",
        email="featured@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    fan = User(
        full_name="Artist Fan",
        email="fan@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    hirer = User(
        full_name="Talent Hirer",
        email="hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    db.add_all([artist, fan, hirer])
    db.commit()
    for row in (artist, fan, hirer):
        db.refresh(row)

    current = {"user": hirer}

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
            first = client.post(f"/api/v1/profile/artists/{artist.id}/follow")
            assert first.status_code == 200
            assert first.json()["followers_count"] == 1
            assert first.json()["fans_count"] == 0
            assert first.json()["is_following"] is True

            # Repeating follow does not inflate the counters.
            repeated = client.post(f"/api/v1/profile/artists/{artist.id}/follow")
            assert repeated.status_code == 200
            assert repeated.json()["followers_count"] == 1

            current["user"] = fan
            fan_follow = client.post(f"/api/v1/profile/artists/{artist.id}/follow")
            assert fan_follow.status_code == 200
            assert fan_follow.json()["followers_count"] == 2
            assert fan_follow.json()["fans_count"] == 1

            current["user"] = hirer
            unfollowed = client.delete(f"/api/v1/profile/artists/{artist.id}/follow")
            assert unfollowed.status_code == 200
            assert unfollowed.json()["followers_count"] == 1
            assert unfollowed.json()["fans_count"] == 1
            assert unfollowed.json()["is_following"] is False

            current["user"] = artist
            self_follow = client.post(f"/api/v1/profile/artists/{artist.id}/follow")
            assert self_follow.status_code == 400

            current["user"] = hirer
            db.add(ArtistProfileVisibility(artist_user_id=artist.id, is_public=False))
            db.commit()
            hidden = client.get(f"/api/v1/profile/artists/{artist.id}/social")
            assert hidden.status_code == 404
            current["user"] = artist
            owner_view = client.get(f"/api/v1/profile/artists/{artist.id}/social")
            assert owner_view.status_code == 200
            assert owner_view.json()["followers_count"] == 1
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
