from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import CastingApplication, CastingMessage, CastingProject, User


def test_casting_messages_are_rate_limited_per_user_and_window():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()

    hirer = User(
        full_name="Rate Limit Hirer",
        email="rate-limit-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    artist = User(
        full_name="Rate Limit Artist",
        email="rate-limit-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([hirer, artist])
    db.commit()
    db.refresh(hirer)
    db.refresh(artist)

    project = CastingProject(
        hirer_user_id=hirer.id,
        title="Rate Limit Test",
        category="Actor",
        description="Testing message throttling.",
        city="Ayodhya",
        status="open",
    )
    db.add(project)
    db.commit()
    db.refresh(project)

    application = CastingApplication(
        project_id=project.id,
        artist_user_id=artist.id,
        message="I would like to apply.",
        status="submitted",
    )
    db.add(application)
    db.commit()
    db.refresh(application)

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
            endpoint = f"/api/v1/casting-applications/{application.id}/messages"

            for index in range(15):
                sent = client.post(endpoint, json={"body": f"Artist message {index}"})
                assert sent.status_code == 201

            limited = client.post(endpoint, json={"body": "One message too many"})
            assert limited.status_code == 429
            assert "Retry-After" in limited.headers
            assert 1 <= int(limited.headers["Retry-After"]) <= 60
            assert "too quickly" in limited.json()["detail"]

            # The limit is per sender, so the other conversation participant
            # is not blocked by the artist's message volume.
            current["user"] = hirer
            hirer_message = client.post(endpoint, json={"body": "Hirer can still reply"})
            assert hirer_message.status_code == 201

            # Once the artist's rolling 60-second window has elapsed, sending
            # is permitted again.
            current["user"] = artist
            db.query(CastingMessage).filter(
                CastingMessage.sender_user_id == artist.id,
            ).update(
                {
                    CastingMessage.created_at:
                        datetime.now(timezone.utc) - timedelta(seconds=61)
                },
                synchronize_session=False,
            )
            db.commit()

            resumed = client.post(endpoint, json={"body": "Artist can send again"})
            assert resumed.status_code == 201
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
