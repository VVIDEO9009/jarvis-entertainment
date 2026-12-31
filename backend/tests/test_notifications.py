from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.main import app
from app.models import CastingApplication, CastingProject, Notification, User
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

        unread_only = client.get(
            "/api/v1/notifications",
            params={"unread_only": "true"},
            headers=headers,
        )
        assert unread_only.status_code == 200
        assert len(unread_only.json()) == 1
        assert unread_only.json()[0]["is_read"] is False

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


def test_casting_events_create_notifications_for_other_participant():
    client, testing_session, engine, artist_token, hirer_token, ids = _setup()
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
            withdrawn_notice = db.query(Notification).filter_by(
                user_id=ids["hirer"], kind="application_status"
            ).one()
            assert withdrawn_notice.related_type == "casting_project"
            assert withdrawn_notice.related_id == ids["project"]
            assert db.query(CastingApplication).filter_by(id=new_application_id).count() == 1
        finally:
            db.close()
    finally:
        _cleanup(client, engine)

 
def test_artist_can_accept_audition_and_hirer_is_notified():
    client, testing_session, engine, artist_token, hirer_token, ids = _setup()
    try:
        artist_headers = {"Authorization": f"Bearer {artist_token}"}
        hirer_headers = {"Authorization": f"Bearer {hirer_token}"}
        scheduled = client.put(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition",
            headers=hirer_headers,
            json={"scheduled_at": (datetime.now(timezone.utc) + timedelta(days=2)).isoformat(), "mode": "offline", "location": "Ayodhya Studio"},
        )
        assert scheduled.status_code == 200
        accepted = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers, json={"response": "accepted"},
        )
        assert accepted.status_code == 200 and accepted.json()["status"] == "accepted"
        repeated = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers, json={"response": "accepted"},
        )
        assert repeated.status_code == 200
        reversed_response = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers, json={"response": "declined"},
        )
        assert reversed_response.status_code == 409
        wrong_role = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=hirer_headers, json={"response": "accepted"},
        )
        assert wrong_role.status_code == 403
        db = testing_session()
        try:
            notice = db.query(Notification).filter_by(user_id=ids["hirer"], kind="audition").one()
            assert notice.related_type == "casting_project"
            assert notice.related_id == ids["project"]
        finally:
            db.close()
    finally:
        _cleanup(client, engine)


def test_artist_can_decline_audition_and_hirer_is_notified():
    client, testing_session, engine, artist_token, hirer_token, ids = _setup()
    try:
        artist_headers = {"Authorization": f"Bearer {artist_token}"}
        hirer_headers = {"Authorization": f"Bearer {hirer_token}"}
        scheduled = client.put(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition",
            headers=hirer_headers,
            json={"scheduled_at": (datetime.now(timezone.utc) + timedelta(days=3)).isoformat(), "mode": "online", "meeting_url": "https://meet.example.test/audition"},
        )
        assert scheduled.status_code == 200
        declined = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers, json={"response": "declined"},
        )
        assert declined.status_code == 200 and declined.json()["status"] == "declined"
        db = testing_session()
        try:
            notice = db.query(Notification).filter_by(user_id=ids["hirer"], kind="audition").one()
            assert notice.related_type == "casting_project"
            assert notice.related_id == ids["project"]
        finally:
            db.close()
    finally:
        _cleanup(client, engine)

 
def test_artist_can_accept_audition_and_hirer_is_notified():
    client, testing_session, engine, artist_token, hirer_token, ids = _setup()
    try:
        artist_headers = {"Authorization": f"Bearer {artist_token}"}
        hirer_headers = {"Authorization": f"Bearer {hirer_token}"}
        scheduled = client.put(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition",
            headers=hirer_headers,
            json={"scheduled_at": (datetime.now(timezone.utc) + timedelta(days=2)).isoformat(), "mode": "offline", "location": "Ayodhya Studio"},
        )
        assert scheduled.status_code == 200
        accepted = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers, json={"response": "accepted"},
        )
        assert accepted.status_code == 200 and accepted.json()["status"] == "accepted"
        repeated = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers, json={"response": "accepted"},
        )
        assert repeated.status_code == 200
        reversed_response = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers, json={"response": "declined"},
        )
        assert reversed_response.status_code == 409
        wrong_role = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=hirer_headers, json={"response": "accepted"},
        )
        assert wrong_role.status_code == 403
        db = testing_session()
        try:
            notice = db.query(Notification).filter_by(user_id=ids["hirer"], kind="audition").one()
            assert notice.related_type == "casting_project"
            assert notice.related_id == ids["project"]
        finally:
            db.close()
    finally:
        _cleanup(client, engine)


def test_artist_can_decline_audition_and_hirer_is_notified():
    client, testing_session, engine, artist_token, hirer_token, ids = _setup()
    try:
        artist_headers = {"Authorization": f"Bearer {artist_token}"}
        hirer_headers = {"Authorization": f"Bearer {hirer_token}"}
        scheduled = client.put(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition",
            headers=hirer_headers,
            json={"scheduled_at": (datetime.now(timezone.utc) + timedelta(days=3)).isoformat(), "mode": "online", "meeting_url": "https://meet.example.test/audition"},
        )
        assert scheduled.status_code == 200
        declined = client.patch(
            f"/api/v1/casting-projects/{ids['project']}/applications/{ids['application']}/audition/response",
            headers=artist_headers, json={"response": "declined"},
        )
        assert declined.status_code == 200 and declined.json()["status"] == "declined"
        db = testing_session()
        try:
            notice = db.query(Notification).filter_by(user_id=ids["hirer"], kind="audition").one()
            assert notice.related_type == "casting_project"
            assert notice.related_id == ids["project"]
        finally:
            db.close()
    finally:
        _cleanup(client, engine)
