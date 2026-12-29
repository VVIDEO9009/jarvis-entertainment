from fastapi.testclient import TestClient

from app.main import app


client = TestClient(app)


def test_root_reports_application_identity():
    response = client.get("/")
    assert response.status_code == 200
    assert response.json()["app"] == "JARVIS ENTERTAINMENT"
    assert response.json()["status"] == "running"


def test_health_endpoint_reports_ok():
    response = client.get("/api/v1/health")
    assert response.status_code == 200
    assert response.json() == {
        "status": "ok",
        "service": "jarvis-entertainment-api",
    }


def test_admin_endpoint_rejects_missing_authentication():
    response = client.get("/api/v1/admin/me")
    assert response.status_code == 401


def test_artist_image_review_status_requires_authentication():
    response = client.get("/api/v1/portfolio/image-reviews/mine")
    assert response.status_code == 401


def test_admin_quarantined_image_queue_requires_authentication():
    response = client.get("/api/v1/admin/image-reviews")
    assert response.status_code == 401


def test_ai_audition_preparation_requires_artist_authentication():
    response = client.post(
        "/api/v1/ai/audition-preparation",
        json={
            "role_name": "Lead",
            "category": "Acting",
            "script_excerpt": "I came here because I need the truth.",
            "audition_format": "Self-tape",
        },
    )
    assert response.status_code == 401
