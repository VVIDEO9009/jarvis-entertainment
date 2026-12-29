from datetime import date, timedelta

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import User


def test_artist_can_create_update_list_and_delete_availability():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    artist = User(
        full_name="Test Artist", email="availability@example.test",
        password_hash="test-hash", role="artist", is_active=True,
    )
    other_artist = User(
        full_name="Other Artist", email="other-availability@example.test",
        password_hash="test-hash", role="artist", is_active=True,
    )
    hirer = User(
        full_name="Test Hirer", email="hirer-availability@example.test",
        password_hash="test-hash", role="hirer", is_active=True,
    )
    db.add_all([artist, other_artist, hirer])
    db.commit()
    db.refresh(artist)
    db.refresh(other_artist)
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
    target_date = date.today() + timedelta(days=3)
    payload = {"available_date": target_date.isoformat(), "status": "available", "note": "Morning only"}

    try:
        with TestClient(app) as client:
            created = client.put("/api/v1/artist/availability", json=payload)
            assert created.status_code == 200
            assert created.json()["status"] == "available"
            availability_id = created.json()["id"]

            updated = client.put("/api/v1/artist/availability", json={
                **payload, "status": "unavailable", "note": "Booked"
            })
            assert updated.status_code == 200
            assert updated.json()["id"] == availability_id
            assert updated.json()["status"] == "unavailable"
            assert updated.json()["note"] == "Booked"

            listed = client.get("/api/v1/artist/availability")
            assert listed.status_code == 200
            assert len(listed.json()) == 1

            current["user"] = other_artist
            hidden = client.get("/api/v1/artist/availability")
            assert hidden.status_code == 200
            assert hidden.json() == []

            current["user"] = hirer
            forbidden = client.get("/api/v1/artist/availability")
            assert forbidden.status_code == 403

            current["user"] = artist
            deleted = client.delete(f"/api/v1/artist/availability/{availability_id}")
            assert deleted.status_code == 204
            assert client.get("/api/v1/artist/availability").json() == []
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
