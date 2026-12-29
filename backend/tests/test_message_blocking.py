from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import CastingApplication, CastingProject, User


def test_artist_and_hirer_can_block_and_unblock_conversation():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    hirer = User(
        full_name="Block Test Hirer",
        email="block-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    artist = User(
        full_name="Block Test Artist",
        email="block-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    outsider = User(
        full_name="Block Test Outsider",
        email="block-outsider@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([hirer, artist, outsider])
    db.commit()
    db.refresh(hirer)
    db.refresh(artist)
    db.refresh(outsider)

    project = CastingProject(
        hirer_user_id=hirer.id,
        title="Block Safety Test",
        category="Actor",
        description="Testing conversation block controls.",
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
            status_before = client.get(
                f"/api/v1/casting-applications/{application.id}/block-status"
            )
            assert status_before.status_code == 200
            assert status_before.json() == {
                "application_id": application.id,
                "blocked_by_me": False,
                "blocked_by_other": False,
                "can_send_messages": True,
            }

            # A user outside this application cannot block either participant.
            current["user"] = outsider
            forbidden = client.post(
                f"/api/v1/casting-applications/{application.id}/block"
            )
            assert forbidden.status_code == 403

            current["user"] = artist
            blocked = client.post(
                f"/api/v1/casting-applications/{application.id}/block"
            )
            assert blocked.status_code == 201
            assert blocked.json()["blocked"] is True

            duplicate = client.post(
                f"/api/v1/casting-applications/{application.id}/block"
            )
            assert duplicate.status_code == 409

            status_blocked = client.get(
                f"/api/v1/casting-applications/{application.id}/block-status"
            )
            assert status_blocked.json()["blocked_by_me"] is True
            assert status_blocked.json()["can_send_messages"] is False

            # The block prevents both participants from sending new messages.
            artist_send = client.post(
                f"/api/v1/casting-applications/{application.id}/messages",
                json={"body": "Hello from artist"},
            )
            assert artist_send.status_code == 403

            current["user"] = hirer
            hirer_status = client.get(
                f"/api/v1/casting-applications/{application.id}/block-status"
            )
            assert hirer_status.json()["blocked_by_other"] is True
            hirer_send = client.post(
                f"/api/v1/casting-applications/{application.id}/messages",
                json={"body": "Hello from hirer"},
            )
            assert hirer_send.status_code == 403

            # Only the blocker can remove their own block.
            wrong_unblocker = client.delete(
                f"/api/v1/casting-applications/{application.id}/block"
            )
            assert wrong_unblocker.status_code == 404

            current["user"] = artist
            unblocked = client.delete(
                f"/api/v1/casting-applications/{application.id}/block"
            )
            assert unblocked.status_code == 200
            assert unblocked.json()["blocked"] is False

            status_after = client.get(
                f"/api/v1/casting-applications/{application.id}/block-status"
            )
            assert status_after.json()["can_send_messages"] is True

            resumed = client.post(
                f"/api/v1/casting-applications/{application.id}/messages",
                json={"body": "Conversation resumed"},
            )
            assert resumed.status_code == 201
            assert resumed.json()["body"] == "Conversation resumed"
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
