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
