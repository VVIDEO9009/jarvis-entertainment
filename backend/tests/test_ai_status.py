from fastapi.testclient import TestClient

from app.dependencies import get_current_user
from app.main import app
from app.models import User


def test_ai_status_reports_local_brain_and_provider_without_secrets(monkeypatch):
    monkeypatch.delenv("AI_API_KEY", raising=False)
    monkeypatch.delenv("AI_MODEL", raising=False)
    user = User(
        id=991,
        full_name="AI Status Artist",
        email="ai-status@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    app.dependency_overrides[get_current_user] = lambda: user
    try:
        with TestClient(app) as client:
            response = client.get("/api/v1/ai/status")
        assert response.status_code == 200
        payload = response.json()
        assert payload["local_brain"] == "ready"
        assert payload["external_provider_configured"] is False
        assert payload["external_provider_calls_require_opt_in"] is True
        assert "no automated hiring" in payload["decision_policy"]
        assert "api_key" not in payload
    finally:
        app.dependency_overrides.clear()
