import os
from unittest.mock import patch

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import CastingApplication, CastingProject, User


def test_mutual_completion_unlocks_one_review_per_participant():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    hirer = User(
        full_name="Review Hirer",
        email="review-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    artist = User(
        full_name="Review Artist",
        email="review-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    admin = User(
        full_name="Review Admin",
        email="review-admin@example.test",
        password_hash="test-hash",
        role="admin",
        is_active=True,
    )
    outsider = User(
        full_name="Outside User",
        email="review-outsider@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([hirer, artist, outsider, admin])
    db.commit()
    db.refresh(hirer)
    db.refresh(artist)
    db.refresh(outsider)
    db.refresh(admin)
    project = CastingProject(
        hirer_user_id=hirer.id,
        title="Completed Film Role",
        category="Actor",
        description="A completed engagement used to verify mutual ratings.",
        city="Ayodhya",
        status="closed",
    )
    db.add(project)
    db.commit()
    db.refresh(project)
    application = CastingApplication(
        project_id=project.id,
        artist_user_id=artist.id,
        message="I completed the selected role.",
        status="selected",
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
    base = f"/api/v1/casting-applications/{application.id}"
    try:
        with TestClient(app) as client:
            premature = client.post(f"{base}/reviews", json={"rating": 5, "comment": "Great"})
            assert premature.status_code == 409

            first = client.post(f"{base}/completion/confirm")
            assert first.status_code == 200
            assert first.json()["hirer_confirmed"] is True
            assert first.json()["artist_confirmed"] is False
            assert first.json()["completed"] is False

            current["user"] = artist
            pending_notifications = client.get("/api/v1/notifications")
            assert pending_notifications.status_code == 200
            assert len([n for n in pending_notifications.json()
                        if n["kind"] == "casting_completion_confirmation"]) == 1

            current["user"] = hirer
            # Repeated confirmation is idempotent.
            repeated = client.post(f"{base}/completion/confirm")
            assert repeated.status_code == 200
            assert repeated.json()["completed"] is False

            current["user"] = outsider
            forbidden = client.post(f"{base}/completion/confirm")
            assert forbidden.status_code == 403

            current["user"] = artist
            second = client.post(f"{base}/completion/confirm")
            assert second.status_code == 200
            assert second.json()["completed"] is True

            for participant in (hirer, artist):
                current["user"] = participant
                completed_notifications = client.get("/api/v1/notifications")
                assert len([n for n in completed_notifications.json()
                            if n["kind"] == "casting_completed"]) == 1

            current["user"] = artist
            artist_review = client.post(
                f"{base}/reviews",
                json={"rating": 4, "comment": "Professional and punctual."},
            )
            assert artist_review.status_code == 201
            assert artist_review.json()["reviewee_user_id"] == hirer.id
            current["user"] = hirer
            received_review_notifications = client.get("/api/v1/notifications")
            assert len([n for n in received_review_notifications.json()
                        if n["kind"] == "casting_review_received"]) == 1

            current["user"] = artist
            duplicate = client.post(f"{base}/reviews", json={"rating": 5})
            assert duplicate.status_code == 409

            current["user"] = hirer
            hirer_review = client.post(
                f"{base}/reviews",
                json={"rating": 5, "comment": "Excellent performance."},
            )
            assert hirer_review.status_code == 201
            assert hirer_review.json()["reviewee_user_id"] == artist.id

            completion_state = client.get(f"{base}/completion")
            assert completion_state.status_code == 200
            assert completion_state.json()["reviewed_by_current_user"] is True

            summary = client.get(f"/api/v1/users/{artist.id}/ratings")
            assert summary.status_code == 200
            assert summary.json()["average_rating"] == 5.0
            assert summary.json()["review_count"] == 1
            public_review = summary.json()["reviews"][0]
            assert public_review["rating"] == 5
            assert "reviewer_user_id" not in public_review
            assert "application_id" not in public_review

            # Participants cannot report their own engagement review.
            own_report = client.post(
                f"/api/v1/casting-reviews/{hirer_review.json()['id']}/reports",
                json={"reason": "other"},
            )
            assert own_report.status_code == 403

            # The review recipient may report it; a review author may not.
            current["user"] = artist
            report = client.post(
                f"/api/v1/casting-reviews/{hirer_review.json()['id']}/reports",
                json={"reason": "spam", "details": "Please review this content."},
            )
            assert report.status_code == 201
            duplicate_report = client.post(
                f"/api/v1/casting-reviews/{hirer_review.json()['id']}/reports",
                json={"reason": "spam"},
            )
            assert duplicate_report.status_code == 409

            current["user"] = admin
            with patch.dict(os.environ, {"ADMIN_USER_IDS": ""}):
                denied_admin = client.get("/api/v1/admin/casting-review-reports")
                assert denied_admin.status_code == 403

            with patch.dict(os.environ, {"ADMIN_USER_IDS": str(admin.id)}):
                pending = client.get("/api/v1/admin/casting-review-reports")
                assert pending.status_code == 200
                assert len(pending.json()) == 1
                decided = client.patch(
                    f"/api/v1/admin/casting-review-reports/{report.json()['id']}",
                    json={"decision": "hide", "admin_note": "Policy violation confirmed."},
                )
                assert decided.status_code == 200
                assert decided.json()["review_status"] == "hidden"
                assert decided.json()["status"] == "resolved"

            hidden_summary = client.get(f"/api/v1/users/{artist.id}/ratings")
            assert hidden_summary.status_code == 200
            assert hidden_summary.json()["review_count"] == 0
            assert hidden_summary.json()["average_rating"] is None

            invalid_rating = client.post(
                f"{base}/reviews",
                json={"rating": 6},
            )
            assert invalid_rating.status_code == 422
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
