from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import AuditionInvitation, CastingApplication, CastingProject, User


def test_hirer_can_schedule_reschedule_cancel_and_artist_can_view_own_audition():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    hirer = User(full_name="Audition Hirer", email="audition-hirer@example.test",
                 password_hash="test-hash", role="hirer", is_active=True)
    other_hirer = User(full_name="Other Hirer", email="audition-other-hirer@example.test",
                       password_hash="test-hash", role="hirer", is_active=True)
    artist = User(full_name="Audition Artist", email="audition-artist@example.test",
                  password_hash="test-hash", role="artist", is_active=True)
    other_artist = User(full_name="Other Artist", email="audition-other-artist@example.test",
                        password_hash="test-hash", role="artist", is_active=True)
    db.add_all([hirer, other_hirer, artist, other_artist])
    db.commit()
    for user in (hirer, other_hirer, artist, other_artist):
        db.refresh(user)
    project = CastingProject(
        hirer_user_id=hirer.id, title="Audition Project", category="Actor",
        description="A casting project that needs an audition.", city="Ayodhya", status="open",
    )
    db.add(project)
    db.commit()
    db.refresh(project)
    application = CastingApplication(
        project_id=project.id, artist_user_id=artist.id,
        message="I would like to audition for this role.", status="shortlisted",
    )
    db.add(application)
    db.commit()
    db.refresh(application)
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
            url = f"/api/v1/casting-projects/{project.id}/applications/{application.id}/audition"
            future = (datetime.now(timezone.utc) + timedelta(days=3)).isoformat()
            invalid_mode_details = client.put(url, json={
                "scheduled_at": future, "mode": "offline", "instructions": "Bring a monologue."
            })
            assert invalid_mode_details.status_code == 422

            scheduled = client.put(url, json={
                "scheduled_at": future, "mode": "online",
                "meeting_url": "https://meet.example.test/audition",
                "instructions": "Prepare a two-minute monologue.",
            })
            assert scheduled.status_code == 200, scheduled.text
            assert scheduled.json()["status"] == "scheduled"
            assert scheduled.json()["mode"] == "online"

            rescheduled = client.put(url, json={
                "scheduled_at": (datetime.now(timezone.utc) + timedelta(days=5)).isoformat(),
                "mode": "offline", "location": "Studio 4, Ayodhya",
                "instructions": "Bring your portfolio.",
            })
            assert rescheduled.status_code == 200, rescheduled.text
            assert rescheduled.json()["mode"] == "offline"
            assert rescheduled.json()["location"] == "Studio 4, Ayodhya"

            # Only the owning hirer may manage this audition.
            current["user"] = other_hirer
            forbidden_hirer = client.put(url, json={
                "scheduled_at": future, "mode": "online",
                "meeting_url": "https://meet.example.test/audition",
            })
            assert forbidden_hirer.status_code == 404

            # Artist cannot create or modify an invitation.
            current["user"] = artist
            forbidden_artist = client.put(url, json={
                "scheduled_at": future, "mode": "online",
                "meeting_url": "https://meet.example.test/audition",
            })
            assert forbidden_artist.status_code == 403

            # Artist sees the invitation only on their own application history.
            mine = client.get("/api/v1/casting-projects/my-applications")
            assert mine.status_code == 200
            own_row = next(row for row in mine.json() if row["id"] == application.id)
            assert own_row["audition"]["mode"] == "offline"
            assert own_row["audition"]["location"] == "Studio 4, Ayodhya"
            current["user"] = other_artist
            other_mine = client.get("/api/v1/casting-projects/my-applications")
            assert other_mine.status_code == 200
            assert other_mine.json() == []

            # Hirer applicant list also exposes the current invitation.
            current["user"] = hirer
            applicants = client.get(f"/api/v1/casting-projects/{project.id}/applications")
            assert applicants.status_code == 200
            assert applicants.json()[0]["audition"]["status"] == "scheduled"

            cancelled = client.delete(url)
            assert cancelled.status_code == 200
            assert cancelled.json()["status"] == "cancelled"
            # Cancellation preserves history rather than deleting the invitation.
            check = TestingSession()
            saved = check.query(AuditionInvitation).filter_by(application_id=application.id).first()
            assert saved is not None and saved.status == "cancelled"
            check.close()

            missing = client.delete("/api/v1/casting-projects/99999/applications/99999/audition")
            assert missing.status_code == 404
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
