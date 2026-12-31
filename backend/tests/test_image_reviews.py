from io import BytesIO

from fastapi.testclient import TestClient
from PIL import Image
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import routes_image_reviews, routes_portfolio
from app.admin_security import get_admin_user
from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import User


def test_flagged_image_quarantine_reject_appeal_and_approval(monkeypatch, tmp_path):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    artist = User(
        full_name="Test Artist", email="artist@example.test",
        password_hash="test-hash", role="artist", is_active=True,
    )
    hirer = User(
        full_name="Test Hirer", email="hirer@example.test",
        password_hash="test-hash", role="hirer", is_active=True,
    )
    admin = User(
        full_name="Test Admin", email="admin@example.test",
        password_hash="test-hash", role="admin", is_active=True,
    )
    db.add_all([artist, hirer, admin])
    db.commit()
    db.refresh(artist)
    db.refresh(hirer)
    db.refresh(admin)

    def override_db():
        session = TestingSession()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    current_user = {"user": artist}
    app.dependency_overrides[get_current_user] = lambda: current_user["user"]
    app.dependency_overrides[get_admin_user] = lambda: admin
    from app.media_storage import LocalMediaStorage
    test_storage = LocalMediaStorage(tmp_path / "private")
    monkeypatch.setattr(routes_portfolio, "get_media_storage", lambda: test_storage)
    monkeypatch.setattr(routes_image_reviews, "get_media_storage", lambda: test_storage)
    monkeypatch.setattr(routes_portfolio, "scan_image_for_contact_data", lambda _data: ["phone"])

    image = BytesIO()
    Image.new("RGB", (32, 32), "white").save(image, format="PNG")

    try:
        with TestClient(app) as client:
            uploaded = client.post(
                "/api/v1/portfolio/upload",
                files={"file": ("portfolio.png", image.getvalue(), "image/png")},
            )
            assert uploaded.status_code == 202
            review_id = uploaded.json()["review_id"]
            assert uploaded.json()["status"] == "pending_review"

            artist_reviews = client.get("/api/v1/portfolio/image-reviews/mine")
            assert artist_reviews.status_code == 200
            assert artist_reviews.json()[0]["status"] == "pending"

            admin_queue = client.get("/api/v1/admin/image-reviews")
            assert admin_queue.status_code == 200
            assert admin_queue.json()[0]["id"] == review_id
            image_response = client.get(f"/api/v1/admin/image-reviews/{review_id}/image")
            assert image_response.status_code == 200

            rejected = client.patch(
                f"/api/v1/admin/image-reviews/{review_id}",
                json={"decision": "rejected", "review_note": "Please review contact details."},
            )
            assert rejected.status_code == 200
            assert rejected.json()["status"] == "rejected"

            appeal = client.post(
                f"/api/v1/portfolio/image-reviews/{review_id}/appeal",
                json={"reason": "This image does not contain any personal contact details."},
            )
            assert appeal.status_code == 202
            assert appeal.json()["status"] == "appeal_pending"

            approved = client.patch(
                f"/api/v1/admin/image-reviews/{review_id}",
                json={"decision": "approved", "review_note": "Appeal accepted."},
            )
            assert approved.status_code == 200
            assert approved.json()["status"] == "approved"
            assert approved.json()["media_url"].endswith(
                f"/api/v1/portfolio/uploads/{approved.json()['media_url'].rsplit('/', 1)[-1]}"
            )

            # Hirers can also see the status of, and appeal, their flagged uploads.
            current_user["user"] = hirer
            hirer_upload = client.post(
                "/api/v1/portfolio/upload",
                files={"file": ("hirer-logo.png", image.getvalue(), "image/png")},
            )
            assert hirer_upload.status_code == 202
            hirer_review_id = hirer_upload.json()["review_id"]
            hirer_reviews = client.get("/api/v1/portfolio/image-reviews/mine")
            assert hirer_reviews.status_code == 200
            assert any(item["id"] == hirer_review_id for item in hirer_reviews.json())

            hirer_rejected = client.patch(
                f"/api/v1/admin/image-reviews/{hirer_review_id}",
                json={"decision": "rejected", "review_note": "Please review contact details."},
            )
            assert hirer_rejected.status_code == 200
            hirer_appeal = client.post(
                f"/api/v1/portfolio/image-reviews/{hirer_review_id}/appeal",
                json={"reason": "This organization image contains no contact details."},
            )
            assert hirer_appeal.status_code == 202
            assert hirer_appeal.json()["status"] == "appeal_pending"
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
