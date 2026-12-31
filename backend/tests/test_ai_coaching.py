from fastapi.testclient import TestClient

from app.main import app


client = TestClient(app)


def test_audition_prep_requires_authentication():
    response = client.post("/api/v1/ai/audition-prep", json={
        "audition_brief": "Prepare a short monologue.",
        "audition_format": "online",
        "duration_minutes": 10,
    })
    assert response.status_code == 401


def test_profile_coach_requires_authentication():
    response = client.get("/api/v1/ai/profile-coach")
    assert response.status_code == 401


def test_audition_prep_rejects_invalid_format_and_duration_without_authentication():
    invalid_format = client.post("/api/v1/ai/audition-prep", json={
        "audition_format": "public",
        "duration_minutes": 10,
    })
    assert invalid_format.status_code in (401, 422)

    invalid_duration = client.post("/api/v1/ai/audition-prep", json={
        "audition_format": "online",
        "duration_minutes": 90,
    })
    assert invalid_duration.status_code in (401, 422)
