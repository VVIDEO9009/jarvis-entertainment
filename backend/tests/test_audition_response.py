from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import AuditionInvitation, CastingApplication, CastingProject, Notification, User


def test_only_application_artist_can_accept_or_decline_scheduled_audition():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    hirer = User(full_name="Response Hirer", email="response-hirer@example.test",
                 password_hash="test-hash", role="hirer", is_active=True)
    artist = User(full_name="Response Artist", email="response-artist@example.test",
                  password_hash="test-hash", role="artist", is_active=True)
    other_artist = User(full_name="Other Response Artist", email="other-response-artist@example.test",
                        password_hash="test-hash", role="artist", is_active=True)
    db.add_all([hirer, artist, other_artist])
    db.commit()
    for user in (hirer, artist, other_artist):
        db.refresh(user)
    project = CastingProject(
        hirer_user_id=hirer.id, title="Response Project", category="Actor",
        description="A casting project for invitation response.", city="Ayodhya", status="open",
    )
    db.add(project)
    db.commit()
    db.refresh(project)
    application = CastingApplication(
        project_id=project.id, artist_user_id=artist.id,
        message="Please consider my application.", status="shortlisted",
    )
    db.add(application)
    db.commit()
    db.refresh(application)
    invitation = AuditionInvitation(
        application_id=application.id,
        scheduled_at=datetime.now(timezone.utc) + timedelta(days=2),
        mode="online",
        meeting_url="https://meet.example.test/response",
        status="scheduled",
    )
    db.add(invitation)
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
            url = (
                f"/api/v1/casting-projects/{project.id}/applications/"
                f"{application.id}/audition/response"
            )
            current["user"] = hirer
            forbidden = client.patch(url, json={"status": "accepted"})
            assert forbidden.status_code == 403

            current["user"] = other_artist
            wrong_artist = client.patch(url, json={"status": "accepted"})
            assert wrong_artist.status_code == 404

            current["user"] = artist
            accepted = client.patch(url, json={"status": "accepted"})
            assert accepted.status_code == 200, accepted.text
            assert accepted.json()["status"] == "accepted"

            # Repeating the same response is idempotent and does not duplicate notices.
            repeated = client.patch(url, json={"status": "accepted"})
            assert repeated.status_code == 200
            assert repeated.json()["status"] == "accepted"

            # A response cannot be silently reversed after it has been recorded.
            changed = client.patch(url, json={"status": "declined"})
            assert changed.status_code == 409

            session = TestingSession()
            try:
                saved = session.query(AuditionInvitation).filter_by(
                    application_id=application.id
                ).first()
                assert saved.status == "accepted"

                hirer_notices = session.query(Notification).filter_by(
                    user_id=hirer.id, kind="audition", related_id=application.id
                ).all()
                assert len(hirer_notices) == 1
                assert hirer_notices[0].title == "Audition accepted"
                assert "accepted" in hirer_notices[0].body
            finally:
                session.close()
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
