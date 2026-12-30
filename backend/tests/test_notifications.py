from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.main import app
from app.models import CastingApplication, CastingProject, Notification, PushDeviceToken, User
from app.security import create_access_token


def _setup():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)

    db = testing_session()
    artist = User(
        full_name="Artist User",
        email="artist-notify@example.com",
        password_hash="not-used",
        role="artist",
        is_active=True,
        email_verified=True,
        token_version=0,
    )
    hirer = User(
        full_name="Hirer User",
        email="hirer-notify@example.com",
        password_hash="not-used",
        role="hirer",
        is_active=True,
        email_verified=True,
        token_version=0,
    )
    db.add_all([artist, hirer])
    db.flush()
    project = CastingProject(
        hirer_user_id=hirer.id,
        title="Short Film",
        category="Actor",
        description="A short film casting brief for the notification tests.",
        city="Ayodhya",
        status="open",
    )
    db.add(project)
    db.flush()
    application = CastingApplication(
        project_id=project.id,
        artist_user_id=artist.id,
        message="I would like to apply for this acting role.",
        status="submitted",
    )
    db.add(application)
    db.commit()
    artist_token = create_access_token(str(artist.id), artist.role, artist.token_version)
    hirer_token = create_access_token(str(hirer.id), hirer.role, hirer.token_version)
    ids = {"artist": artist.id, "hirer": hirer.id, "project": project.id, "application": application.id}
    db.close()

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    return TestClient(app), testing_session, engine, artist_token, hirer_token, ids


def _cleanup(client, engine):
    app.dependency_overrides.clear()
    client.close()
    Base.metadata.drop_all(bind=engine)
    engine.dispose()


def test_notification_inbox_is_private_and_supports_read_actions():
    client, testing_session, engine, artist_token, hirer_token, ids = _setup()
    try:
        db = testing_session()
        try:
            artist_notice = Notification(
                user_id=ids["artist"],
                title="Your application was shortlisted",
                body="The hirer shortlisted your application.",
                kind="application_status",
            )
            second_artist_notice = Notification(
                user_id=ids["artist"],
                title="Audition scheduled",
                body="Your audition has been scheduled.",
                kind="audition",
            )
            hirer_notice = Notification(
                user_id=ids["hirer"],
                title="New message",
                body="You have a new casting message.",
                kind="message",
            )
            db.add_all([artist_notice, second_artist_notice, hirer_notice])
            db.commit()
            artist_notice_id = artist_notice.id
            hirer_notice_id = hirer_notice.id
        finally:
            db.close()

        headers = {"Authorization": f"Bearer {artist_token}"}
        listing = client.get("/api/v1/notifications", headers=headers)
        assert listing.status_code == 200
        assert len(listing.json()) == 2
        assert all(row["title"] != "New message" for row in listing.json())

        unread = client.get("/api/v1/notifications/unread-count", headers=headers)
        assert unread.json()["unread_count"] == 2

        marked = client.post(
            f"/api/v1/notifications/{artist_notice_id}/read",
            headers=headers,
        )
        assert marked.status_code == 200
        assert marked.json()["is_read"] is True

        forbidden = client.post(
            f"/api/v1/notifications/{hirer_notice_id}/read",
            headers=headers,
        )
        assert forbidden.status_code == 404

        all_read = client.post("/api/v1/notifications/read-all", headers=headers)
        assert all_read.status_code == 200
        assert all_read.json()["updated_count"] == 1

        unread_after = client.get("/api/v1/notifications/unread-count", headers=headers)
        assert unread_after.json()["unread_count"] == 0
    finally:
        _cleanup(client, engine)


def test_casting_events_create_notifications_for_other_participant(monkeypatch):
    client, testing_session, engine, artist_token, hirer_token, ids = _setup()
    dispatched = []
    from app import routes_casting_projects, routes_messages
    monkeypatch.setattr(routes_casting_projects, "dispatch_notification", dispatched.append)
    monkeypatch.setattr(routes_messages, "dispatch_notification", dispatched.append)
    try:
        artist_headers = {"Authorization": f"Bearer {artist_token}"}
        hirer_headers = {"Authorization": f"Bearer {hirer_token}"}

        message = client.post(
            f"/api/v1/casting-applications/{ids['application']}/messages",
            headers=artist_headers,
            json={"body": "Hello, I can attend the audition this week."},
        )
        assert message.status_code == 201

        new_application_project = client.post(
            "/api/v1/casting-projects",
            headers=hirer_headers,
            json={
                "title": "Second Film",
                "category": "Actor",
                "description": "A second casting project created for notifications.",
                "city": "Lucknow",
            },
        )
        assert new_application_project.status_code == 201
        project_id = new_application_project.json()["id"]

        applied = client.post(
            f"/api/v1/casting-projects/{project_id}/applications",
            headers=artist_headers,
            json={"message": "I would like to be considered for this role."},
        )
        assert applied.status_code == 201
        new_application_id = applied.json()["id"]

        status_update = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}",
            headers=hirer_headers,
            json={"status": "shortlisted"},
        )
        assert status_update.status_code == 200

        audition = client.put(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition",
            headers=hirer_headers,
            json={
                "scheduled_at": (datetime.now(timezone.utc) + timedelta(days=2)).isoformat(),
                "mode": "offline",
                "location": "Ayodhya Studio",
                "instructions": "Bring your portfolio.",
            },
        )
        assert audition.status_code == 200

        cancelled = client.delete(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition",
            headers=hirer_headers,
        )
        assert cancelled.status_code == 200
        assert cancelled.json()["status"] == "cancelled"

        withdrawn = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/withdraw",
            headers=artist_headers,
        )
        assert withdrawn.status_code == 200

        db = testing_session()
        try:
            artist_kinds = {
                row.kind for row in db.query(Notification).filter_by(user_id=ids["artist"]).all()
            }
            hirer_kinds = {
                row.kind for row in db.query(Notification).filter_by(user_id=ids["hirer"]).all()
            }
            assert {"application_status", "audition"}.issubset(artist_kinds)
            assert {"message", "application", "application_status"}.issubset(hirer_kinds)
            scheduled_notice = db.query(Notification).filter_by(
                user_id=ids["artist"],
                kind="audition",
                title="Audition scheduled",
            ).one()
            assert scheduled_notice.related_type == "casting_application"
            assert scheduled_notice.related_id == ids["application"]
            withdrawn_notice = db.query(Notification).filter_by(
                user_id=ids["hirer"], kind="application_status"
            ).one()
            assert withdrawn_notice.related_type == "casting_project"
            assert withdrawn_notice.related_id == ids["project"]
            assert db.query(CastingApplication).filter_by(id=new_application_id).count() == 1
            assert len(dispatched) == 6
        finally:
            db.close()
    finally:
        _cleanup(client, engine)



def test_artist_audition_response_notifies_hirer_once_and_is_idempotent(monkeypatch):
    client, testing_session, engine, artist_token, hirer_token, ids = _setup()
    dispatched = []
    from app import routes_casting_projects
    monkeypatch.setattr(routes_casting_projects, "dispatch_notification", dispatched.append)
    try:
        artist_headers = {"Authorization": f"Bearer {artist_token}"}
        hirer_headers = {"Authorization": f"Bearer {hirer_token}"}
        scheduled = client.put(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition",
            headers=hirer_headers,
            json={
                "scheduled_at": (datetime.now(timezone.utc) + timedelta(days=2)).isoformat(),
                "mode": "offline",
                "location": "Ayodhya Studio",
            },
        )
        assert scheduled.status_code == 200
        assert scheduled.json()["status"] == "scheduled"

        accepted = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers,
            json={"response": "accepted"},
        )
        assert accepted.status_code == 200
        assert accepted.json()["status"] == "accepted"

        # Repeating the same answer is safe and must not create a second notice.
        repeated = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers,
            json={"response": "accepted"},
        )
        assert repeated.status_code == 200
        assert repeated.json()["status"] == "accepted"

        # A response cannot be reversed after it has been recorded.
        reversed_response = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers,
            json={"response": "declined"},
        )
        assert reversed_response.status_code == 409

        # Only the invited artist may respond.
        wrong_role = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=hirer_headers,
            json={"response": "accepted"},
        )
        assert wrong_role.status_code == 403

        db = testing_session()
        try:
            hirer_notices = db.query(Notification).filter_by(
                user_id=ids["hirer"], kind="audition"
            ).all()
            assert len(hirer_notices) == 1
            assert "accepted" in hirer_notices[0].body
            assert hirer_notices[0].related_type == "casting_project"
            assert hirer_notices[0].related_id == ids["project"]
            assert len(dispatched) == 2  # one schedule, one artist response
        finally:
            db.close()
    finally:
        _cleanup(client, engine)


def test_artist_can_decline_audition_and_hirer_receives_notice(monkeypatch):
    client, testing_session, engine, artist_token, hirer_token, ids = _setup()
    dispatched = []
    from app import routes_casting_projects
    monkeypatch.setattr(routes_casting_projects, "dispatch_notification", dispatched.append)
    try:
        artist_headers = {"Authorization": f"Bearer {artist_token}"}
        hirer_headers = {"Authorization": f"Bearer {hirer_token}"}
        scheduled = client.put(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition",
            headers=hirer_headers,
            json={
                "scheduled_at": (datetime.now(timezone.utc) + timedelta(days=3)).isoformat(),
                "mode": "online",
                "meeting_url": "https://meet.example.test/audition",
            },
        )
        assert scheduled.status_code == 200

        declined = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers,
            json={"response": "declined"},
        )
        assert declined.status_code == 200
        assert declined.json()["status"] == "declined"

        db = testing_session()
        try:
            hirer_notice = db.query(Notification).filter_by(
                user_id=ids["hirer"], kind="audition"
            ).one()
            assert "declined" in hirer_notice.body
            assert len(dispatched) == 2
        finally:
            db.close()
    finally:
        _cleanup(client, engine)


def test_push_device_registration_is_authenticated_idempotent_and_user_scoped():
    client, testing_session, engine, artist_token, hirer_token, ids = _setup()
    token = "fcm-test-device-token-0123456789"
    try:
        artist_headers = {"Authorization": f"Bearer {artist_token}"}
        hirer_headers = {"Authorization": f"Bearer {hirer_token}"}

        unauthorized = client.post(
            "/api/v1/push/devices",
            json={"token": token, "platform": "android"},
        )
        assert unauthorized.status_code == 401

        registered = client.post(
            "/api/v1/push/devices",
            headers=artist_headers,
            json={"token": token, "platform": "android"},
        )
        assert registered.status_code == 200
        assert registered.json() == {"registered": True, "platform": "android"}

        # Re-registration updates the same installation rather than duplicating it.
        repeated = client.post(
            "/api/v1/push/devices",
            headers=artist_headers,
            json={"token": token, "platform": "ios"},
        )
        assert repeated.status_code == 200
        db = testing_session()
        try:
            rows = db.query(PushDeviceToken).filter_by(token=token).all()
            assert len(rows) == 1
            assert rows[0].user_id == ids["artist"]
            assert rows[0].platform == "ios"
            assert rows[0].is_active is True
        finally:
            db.close()

        # Another account cannot disable a token it does not own.
        outsider_delete = client.request(
            "DELETE",
            "/api/v1/push/devices",
            headers=hirer_headers,
            json={"token": token, "platform": "ios"},
        )
        assert outsider_delete.status_code == 200
        assert outsider_delete.json()["registered"] is False
        db = testing_session()
        try:
            assert db.query(PushDeviceToken).filter_by(token=token).one().is_active is True
        finally:
            db.close()

        removed = client.request(
            "DELETE",
            "/api/v1/push/devices",
            headers=artist_headers,
            json={"token": token, "platform": "ios"},
        )
        assert removed.status_code == 200
        db = testing_session()
        try:
            assert db.query(PushDeviceToken).filter_by(token=token).one().is_active is False
        finally:
            db.close()

        # A device token may be re-bound after a user switches accounts.
        rebound = client.post(
            "/api/v1/push/devices",
            headers=hirer_headers,
            json={"token": token, "platform": "android"},
        )
        assert rebound.status_code == 200
        db = testing_session()
        try:
            row = db.query(PushDeviceToken).filter_by(token=token).one()
            assert row.user_id == ids["hirer"]
            assert row.platform == "android"
            assert row.is_active is True
        finally:
            db.close()
    finally:
        _cleanup(client, engine)


def test_push_device_registration_validates_platform_and_token_length():
    client, testing_session, engine, artist_token, _, _ = _setup()
    try:
        headers = {"Authorization": f"Bearer {artist_token}"}
        invalid_platform = client.post(
            "/api/v1/push/devices",
            headers=headers,
            json={"token": "fcm-test-device-token-0123456789", "platform": "windows"},
        )
        assert invalid_platform.status_code == 422
        short_token = client.post(
            "/api/v1/push/devices",
            headers=headers,
            json={"token": "short", "platform": "android"},
        )
        assert short_token.status_code == 422
    finally:
        _cleanup(client, engine)
