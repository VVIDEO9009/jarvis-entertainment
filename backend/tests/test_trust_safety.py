import os
from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.main import app
from app.models import CastingProject, User
from app.security import create_access_token


def _setup(monkeypatch):
    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    artist = User(full_name="Artist", email="artist-trust@example.test", password_hash="x", role="artist", is_active=True, email_verified=True, token_version=0)
    hirer = User(full_name="Hirer", email="hirer-trust@example.test", password_hash="x", role="hirer", is_active=True, email_verified=True, token_version=0)
    other_hirer = User(full_name="Other Hirer", email="other-hirer-trust@example.test", password_hash="x", role="hirer", is_active=True, email_verified=True, token_version=0)
    admin = User(full_name="Admin", email="admin-trust@example.test", password_hash="x", role="admin", is_active=True, email_verified=True, token_version=0)
    db.add_all([artist, hirer, other_hirer, admin])
    db.flush()
    project = CastingProject(hirer_user_id=hirer.id, title="Feature Film", category="Actor", description="Casting details for a feature film project.", city="Ayodhya", status="open")
    own_project = CastingProject(hirer_user_id=artist.id, title="Second Film", category="Actor", description="Casting details for another feature film.", city="Lucknow", status="open")
    db.add_all([project, own_project])
    db.commit()
    ids = {"artist": artist.id, "hirer": hirer.id, "other_hirer": other_hirer.id, "admin": admin.id, "project": project.id, "own_project": own_project.id}
    tokens = {key: create_access_token(str(user.id), user.role, user.token_version) for key, user in [("artist", artist), ("hirer", hirer), ("other_hirer", other_hirer), ("admin", admin)]}
    db.close()

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    monkeypatch.setenv("ADMIN_USER_IDS", str(ids["admin"]))
    return TestClient(app), engine, ids, {key: {"Authorization": f"Bearer {value}"} for key, value in tokens.items()}


def _cleanup(client, engine):
    app.dependency_overrides.clear()
    client.close()
    Base.metadata.drop_all(bind=engine)
    engine.dispose()


def test_hirer_verification_requires_hirer_and_manual_admin_approval(monkeypatch):
    client, engine, ids, headers = _setup(monkeypatch)
    payload = {
        "organization_name": "JARVIS Casting Studio",
        "organization_type": "Production company",
        "website_url": "https://studio.example.test",
        "public_reference": "Public company registration listing",
    }
    try:
        denied = client.post("/api/v1/hirer-verification", headers=headers["artist"], json=payload)
        assert denied.status_code == 403

        submitted = client.post("/api/v1/hirer-verification", headers=headers["hirer"], json=payload)
        assert submitted.status_code == 201
        verification_id = submitted.json()["id"]
        assert submitted.json()["status"] == "pending"
        assert "public_reference" not in submitted.json()

        # Unapproved hirers must never receive a public verified badge.
        unapproved_badge = client.get(
            f"/api/v1/hirer-verification/{ids['hirer']}/public",
            headers=headers["artist"],
        )
        assert unapproved_badge.status_code == 200
        assert unapproved_badge.json()["verified"] is False

        # Verification status is restricted to the owning hirer.
        other_hirer_status = client.get(
            "/api/v1/hirer-verification/me",
            headers=headers["other_hirer"],
        )
        assert other_hirer_status.status_code == 200
        assert other_hirer_status.json()["status"] == "not_submitted"

        non_admin_review = client.patch(
            f"/api/v1/admin/hirer-verifications/{verification_id}",
            headers=headers["artist"],
            json={"decision": "approved"},
        )
        assert non_admin_review.status_code == 403

        credential_url = dict(payload, website_url="https://user:password@studio.example.test")
        invalid_credentials = client.post(
            "/api/v1/hirer-verification",
            headers=headers["other_hirer"],
            json=credential_url,
        )
        assert invalid_credentials.status_code == 422

        duplicate = client.post("/api/v1/hirer-verification", headers=headers["hirer"], json=payload)
        assert duplicate.status_code == 409

        http_website = dict(payload, website_url="http://studio.example.test")
        invalid_url = client.post("/api/v1/hirer-verification", headers=headers["other_hirer"], json=http_website)
        assert invalid_url.status_code == 422

        pending = client.get("/api/v1/admin/hirer-verifications", headers=headers["admin"])
        assert pending.status_code == 200
        assert pending.json()[0]["public_reference"] == payload["public_reference"]

        approved = client.patch(
            f"/api/v1/admin/hirer-verifications/{verification_id}",
            headers=headers["admin"],
            json={"decision": "approved", "review_note": "Public information checked."},
        )
        assert approved.status_code == 200
        assert approved.json()["status"] == "approved"
        assert approved.json()["reviewed_at"] is not None

        public_badge = client.get(
            f"/api/v1/hirer-verification/{ids['hirer']}/public",
            headers=headers["artist"],
        )
        assert public_badge.status_code == 200
        assert public_badge.json()["verified"] is True
        assert public_badge.json()["organization_name"] == payload["organization_name"]
        assert "public_reference" not in public_badge.json()
        assert "review_note" not in public_badge.json()

        discovery = client.get("/api/v1/casting-projects/open", headers=headers["artist"])
        assert discovery.status_code == 200
        matching = next(item for item in discovery.json() if item["id"] == ids["project"])
        assert matching["hirer_verified"] is True

        repeat = client.patch(
            f"/api/v1/admin/hirer-verifications/{verification_id}",
            headers=headers["admin"],
            json={"decision": "rejected"},
        )
        assert repeat.status_code == 409
    finally:
        _cleanup(client, engine)




def test_hirer_verified_badge_is_consistent_across_owned_project_responses(monkeypatch):
    client, engine, ids, headers = _setup(monkeypatch)
    try:
        payload = {
            "organization_name": "JARVIS Casting Studio",
            "organization_type": "Production company",
            "website_url": "https://studio.example.test",
            "public_reference": "Public company registration listing",
        }
        submitted = client.post(
            "/api/v1/hirer-verification", headers=headers["hirer"], json=payload
        )
        assert submitted.status_code == 201
        verification_id = submitted.json()["id"]
        approved = client.patch(
            f"/api/v1/admin/hirer-verifications/{verification_id}",
            headers=headers["admin"],
            json={"decision": "approved", "review_note": "Public information checked."},
        )
        assert approved.status_code == 200

        created = client.post(
            "/api/v1/casting-projects",
            headers=headers["hirer"],
            json={
                "title": "Verified casting project",
                "category": "Actor",
                "description": "A verified hirer is creating this casting project.",
                "city": "Ayodhya",
            },
        )
        assert created.status_code == 201
        project_id = created.json()["id"]
        assert created.json()["hirer_verified"] is True

        mine = client.get("/api/v1/casting-projects/mine", headers=headers["hirer"])
        assert mine.status_code == 200
        assert mine.json()
        assert all(item["hirer_verified"] is True for item in mine.json())

        updated = client.put(
            f"/api/v1/casting-projects/{project_id}",
            headers=headers["hirer"],
            json={
                "title": "Updated verified casting",
                "category": "Actor",
                "description": "The updated project remains owned by a verified hirer.",
                "city": "Lucknow",
            },
        )
        assert updated.status_code == 200
        assert updated.json()["hirer_verified"] is True

        closed = client.patch(
            f"/api/v1/casting-projects/{project_id}/close",
            headers=headers["hirer"],
        )
        assert closed.status_code == 200
        assert closed.json()["hirer_verified"] is True
    finally:
        _cleanup(client, engine)

def test_project_reports_are_private_deduplicated_and_admin_reviewed(monkeypatch):
    client, engine, ids, headers = _setup(monkeypatch)
    payload = {"reason": "suspicious_payment", "details": "Listing requests an advance fee."}
    try:
        forbidden = client.post(
            f"/api/v1/casting-projects/{ids['project']}/reports",
            headers=headers["hirer"],
            json=payload,
        )
        assert forbidden.status_code == 403

        invalid_reason = client.post(
            f"/api/v1/casting-projects/{ids['project']}/reports",
            headers=headers["artist"],
            json={"reason": "not_a_valid_reason"},
        )
        assert invalid_reason.status_code == 422

        own_listing = client.post(
            f"/api/v1/casting-projects/{ids['own_project']}/reports",
            headers=headers["artist"],
            json=payload,
        )
        assert own_listing.status_code == 409

        submitted = client.post(
            f"/api/v1/casting-projects/{ids['project']}/reports",
            headers=headers["artist"],
            json=payload,
        )
        assert submitted.status_code == 201
        report_id = submitted.json()["id"]

        duplicate = client.post(
            f"/api/v1/casting-projects/{ids['project']}/reports",
            headers=headers["artist"],
            json=payload,
        )
        assert duplicate.status_code == 409

        # A non-admin cannot inspect private reports.
        denied = client.get("/api/v1/admin/casting-project-reports", headers=headers["hirer"])
        assert denied.status_code == 403

        listing = client.get("/api/v1/admin/casting-project-reports", headers=headers["admin"])
        assert listing.status_code == 200
        assert listing.json()[0]["details"] == payload["details"]

        resolved = client.patch(
            f"/api/v1/admin/casting-project-reports/{report_id}",
            headers=headers["admin"],
            json={"decision": "resolved", "review_note": "Reviewed manually."},
        )
        assert resolved.status_code == 200
        assert resolved.json()["status"] == "resolved"

        repeat = client.patch(
            f"/api/v1/admin/casting-project-reports/{report_id}",
            headers=headers["admin"],
            json={"decision": "dismissed"},
        )
        assert repeat.status_code == 409
    finally:
        _cleanup(client, engine)


def test_artist_discovery_excludes_expired_open_castings(monkeypatch):
    client, engine, ids, headers = _setup(monkeypatch)
    session_factory = sessionmaker(bind=engine)
    db = session_factory()
    try:
        expired = CastingProject(
            hirer_user_id=ids["hirer"],
            title="Expired Casting",
            category="Actor",
            description="This casting deadline has already passed.",
            city="Ayodhya",
            status="open",
            deadline=datetime.now(timezone.utc) - timedelta(days=1),
        )
        future = CastingProject(
            hirer_user_id=ids["hirer"],
            title="Future Casting",
            category="Actor",
            description="This casting is still accepting applications.",
            city="Ayodhya",
            status="open",
            deadline=datetime.now(timezone.utc) + timedelta(days=1),
        )
        db.add_all([expired, future])
        db.commit()
        expired_id, future_id = expired.id, future.id
    finally:
        db.close()

    try:
        response = client.get("/api/v1/casting-projects/open", headers=headers["artist"])
        assert response.status_code == 200
        returned_ids = {item["id"] for item in response.json()}
        assert expired_id not in returned_ids
        assert future_id in returned_ids
        assert ids["project"] in returned_ids
    finally:
        _cleanup(client, engine)
