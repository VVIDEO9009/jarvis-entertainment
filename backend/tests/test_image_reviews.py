from io import BytesIO

import pytest

from fastapi.testclient import TestClient
from PIL import Image
from sqlalchemy import create_engine
from sqlalchemy.orm import Session, sessionmaker
from sqlalchemy.pool import StaticPool
from starlette.requests import Request

from app import routes_image_reviews, routes_portfolio
from app.admin_security import get_admin_user
from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import PortfolioImageReview, UploadedMedia, User
from app.routes_image_reviews import AdminImageReviewDecision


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

def test_approval_restores_quarantine_when_database_flush_fails(monkeypatch, tmp_path):
    from app.media_storage import LocalMediaStorage

    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    artist = User(
        full_name="Flush Test Artist",
        email="flush-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    admin = User(
        full_name="Flush Test Admin",
        email="flush-admin@example.test",
        password_hash="test-hash",
        role="admin",
        is_active=True,
    )
    db.add_all([artist, admin])
    db.commit()
    db.refresh(artist)
    db.refresh(admin)

    review = PortfolioImageReview(
        owner_user_id=artist.id,
        storage_name="quarantine-flush-failure.png",
        mime_type="image/png",
        detected_categories="phone",
        status="pending",
    )
    db.add(review)
    db.commit()
    db.refresh(review)

    storage = LocalMediaStorage(tmp_path / "private")
    storage.save(review.storage_name, b"private-test-image", "image/png", quarantine=True)
    monkeypatch.setattr(routes_image_reviews, "get_media_storage", lambda: storage)

    original_flush = Session.flush

    def fail_when_uploaded_media_is_pending(session, objects=None):
        if any(isinstance(item, UploadedMedia) for item in session.new):
            raise RuntimeError("simulated database flush failure")
        return original_flush(session, objects)

    monkeypatch.setattr(Session, "flush", fail_when_uploaded_media_is_pending)
    request = Request({
        "type": "http",
        "asgi": {"version": "3.0"},
        "http_version": "1.1",
        "method": "PATCH",
        "scheme": "https",
        "path": f"/api/v1/admin/image-reviews/{review.id}",
        "raw_path": f"/api/v1/admin/image-reviews/{review.id}".encode(),
        "query_string": b"",
        "headers": [],
        "server": ("testserver", 443),
        "client": ("127.0.0.1", 12345),
    })

    try:
        with pytest.raises(RuntimeError, match="simulated database flush failure"):
            routes_image_reviews.decide_image_review(
                review.id,
                request,
                AdminImageReviewDecision(decision="approved"),
                admin,
                db,
            )

        assert storage.exists(review.storage_name, quarantine=True)
        assert not storage.exists(review.storage_name, quarantine=False)
        db.expire_all()
        persisted = db.get(PortfolioImageReview, review.id)
        assert persisted.status == "pending"
        assert persisted.uploaded_media_id is None
        assert db.query(UploadedMedia).count() == 0
    finally:
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
