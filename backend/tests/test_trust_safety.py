from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.admin_security import get_admin_user
from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import CastingProject, HirerVerification, User
from app.routes_messages import contains_contact_details


def _setup():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    hirer = User(
        full_name="Studio Hirer", email="trust-hirer@example.test",
        password_hash="test-hash", role="hirer", is_active=True, email_verified=True,
    )
    artist = User(
        full_name="Trust Artist", email="trust-artist@example.test",
        password_hash="test-hash", role="artist", is_active=True, email_verified=True,
    )
    admin = User(
        full_name="Trust Admin", email="trust-admin@example.test",
        password_hash="test-hash", role="admin", is_active=True, email_verified=True,
    )
    db.add_all([hirer, artist, admin])
    db.commit()
    db.refresh(hirer)
    db.refresh(artist)
    db.refresh(admin)
    ids = {"hirer": hirer.id, "artist": artist.id, "admin": admin.id}
    db.close()
    current = {"user": hirer, "hirer": hirer, "admin": admin}

    def override_db():
        session = TestingSession()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: current["user"]
    app.dependency_overrides[get_admin_user] = lambda: current["admin"]
    return TestClient(app), TestingSession, engine, current, ids


def _cleanup(client, engine):
    app.dependency_overrides.clear()
    client.close()
    Base.metadata.drop_all(bind=engine)
    engine.dispose()


def test_hirer_verification_requires_hirer_and_manual_admin_approval():
    client, session_factory, engine, current, ids = _setup()
    try:
        body = {
            "organization_name": "Ayodhya Film Studio",
            "organization_type": "Production house",
            "website_url": "https://example.org",
            "public_registration_reference": "PUBLIC-REG-2026",
        }
        submitted = client.post("/api/v1/hirer-verification", json=body)
        assert submitted.status_code == 201
        assert submitted.json()["status"] == "pending"
        verification_id = submitted.json()["id"]

        me = client.get("/api/v1/hirer-verification/me")
        assert me.status_code == 200
        assert me.json()["organization_name"] == body["organization_name"]

        insecure = client.post(
            "/api/v1/hirer-verification",
            json={**body, "website_url": "http://example.org"},
        )
        assert insecure.status_code == 422

        private_id = client.post(
            "/api/v1/hirer-verification",
            json={**body, "public_registration_reference": "123456789012"},
        )
        assert private_id.status_code == 422
        # Commonly formatted variants must be rejected as private IDs too.
        for private_reference in ("1234 5678 9012", "1234-5678-9012", "ABCDE 1234 F"):
            formatted_private_id = client.post(
                "/api/v1/hirer-verification",
                json={**body, "public_registration_reference": private_reference},
            )
            assert formatted_private_id.status_code == 422

        pending = client.get("/api/v1/hirer-verification/admin/pending")
        assert pending.status_code == 200
        assert [row["id"] for row in pending.json()] == [verification_id]

        approved = client.patch(
            f"/api/v1/hirer-verification/admin/{verification_id}",
            json={"decision": "approved", "review_note": "Organization details reviewed."},
        )
        assert approved.status_code == 200
        assert approved.json()["status"] == "approved"
        assert approved.json()["reviewed_by"] == ids["admin"]

        project = client.post(
            "/api/v1/casting-projects",
            json={
                "title": "Verified Hirer Casting",
                "category": "Actor",
                "description": "A casting project created after organization approval.",
                "city": "Ayodhya",
            },
        )
        assert project.status_code == 201
        current["user"] = type("Artist", (), {
            "id": ids["artist"], "role": "artist", "full_name": "Trust Artist"
        })()
        listings = client.get("/api/v1/casting-projects/open")
        assert listings.status_code == 200
        assert listings.json()[0]["hirer_verified"] is True

        current["user"] = current["hirer"] if "hirer" in current else current["user"]
        duplicate = client.post("/api/v1/hirer-verification", json=body)
        assert duplicate.status_code == 409

        current["user"] = current["admin"]
        forbidden = client.post("/api/v1/hirer-verification", json=body)
        assert forbidden.status_code == 403
    finally:
        _cleanup(client, engine)


def test_project_scam_hints_are_advisory_and_project_reports_are_reviewable():
    client, session_factory, engine, current, ids = _setup()
    try:
        created = client.post(
            "/api/v1/casting-projects",
            json={
                "title": "Actor for short film",
                "category": "Actor",
                "description": "Looking for an actor for a short film production.",
                "city": "Ayodhya",
                "compensation": "Registration fee required before guaranteed selection",
            },
        )
        assert created.status_code == 201
        project_id = created.json()["id"]

        db = session_factory()
        try:
            project = db.get(CastingProject, project_id)
            assert set(project.safety_risk_flags.split(",")) == {
                "upfront_fee_request", "guaranteed_selection_claim"
            }
            # Internal risk markers are not exposed in public project responses.
            assert "safety_risk_flags" not in created.json()
        finally:
            db.close()

        current["user"] = current["admin"]
        not_artist = client.post(
            f"/api/v1/casting-projects/{project_id}/report",
            json={"reason": "scam"},
        )
        assert not_artist.status_code == 403

        current["user"] = type("Artist", (), {
            "id": ids["artist"], "role": "artist", "full_name": "Trust Artist"
        })()
        report = client.post(
            f"/api/v1/casting-projects/{project_id}/report",
            json={"reason": "upfront_fee", "details": "Listing asks applicants to pay a fee."},
        )
        assert report.status_code == 201
        report_id = report.json()["id"]

        current["user"] = type("Artist", (), {
            "id": ids["artist"], "role": "artist", "full_name": "Trust Artist"
        })()
        listings = client.get("/api/v1/casting-projects/open")
        assert listings.status_code == 200
        assert listings.json()[0]["hirer_verified"] is False

        duplicate = client.post(
            f"/api/v1/casting-projects/{project_id}/report",
            json={"reason": "scam"},
        )
        assert duplicate.status_code == 409

        current["user"] = current["admin"]
        reports = client.get("/api/v1/admin/project-reports")
        assert reports.status_code == 200
        assert reports.json()[0]["id"] == report_id

        signals = client.get("/api/v1/admin/risk-signals")
        assert signals.status_code == 200
        assert signals.json()["flagged_projects"][0]["project_id"] == project_id
        assert signals.json()["flagged_projects"][0]["review_required"] is True

        reviewed = client.patch(
            f"/api/v1/admin/project-reports/{report_id}",
            json={"decision": "reviewed"},
        )
        assert reviewed.status_code == 200
        assert reviewed.json()["status"] == "reviewed"
    finally:
        _cleanup(client, engine)



def test_message_contact_filter_removes_unicode_format_controls_before_matching():
    assert contains_contact_details("contact me at talent@example.com")
    assert contains_contact_details("te\u200blegram")
    assert contains_contact_details("hello\u2060@\u200bexample.com")
    assert contains_contact_details("+91 98765\u200b43210")
    assert not contains_contact_details("I am available for the audition next week.")
