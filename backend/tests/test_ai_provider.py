import json
from types import SimpleNamespace

from app import ai_provider, routes_ai


class FakeResponse:
    def __init__(self, payload, status_code=200):
        self._payload = payload
        self.status_code = status_code

    def raise_for_status(self):
        if self.status_code >= 400:
            import httpx
            raise httpx.HTTPStatusError("provider error", request=None, response=None)

    def json(self):
        return self._payload


def test_provider_is_disabled_without_credentials(monkeypatch):
    monkeypatch.delenv("AI_API_KEY", raising=False)
    monkeypatch.delenv("AI_MODEL", raising=False)
    assert ai_provider.ai_provider_is_configured() is False
    assert ai_provider.enhance_profile_coaching(
        role="artist", category="Actor", city="Ayodhya", portfolio_count=2
    ) is None


def test_provider_sends_only_minimized_profile_facts(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    captured = {}

    def fake_post(url, **kwargs):
        captured["url"] = url
        captured.update(kwargs)
        return FakeResponse({
            "choices": [{"message": {"content": json.dumps({
                "tips": ["Add a recent showreel.", "Keep your casting skills current."]
            })}}]
        })

    monkeypatch.setattr(ai_provider.httpx, "post", fake_post)
    tips = ai_provider.enhance_profile_coaching(
        role="artist",
        category="Actor",
        city="Ayodhya",
        portfolio_count=2,
        organization_name="Do not send this",
    )

    assert tips == ["Add a recent showreel.", "Keep your casting skills current."]
    assert captured["url"] == "https://api.openai.com/v1/chat/completions"
    assert captured["headers"]["Authorization"] == "Bearer test-secret"
    user_message = captured["json"]["messages"][1]["content"]
    facts = json.loads(user_message)
    assert facts == {
        "account_role": "artist",
        "artist_category": "Actor",
        "city": "Ayodhya",
        "public_portfolio_sample_count": 2,
        "organization_name_present": True,
    }
    assert "email" not in user_message.lower()
    assert "phone" not in user_message.lower()


def test_provider_rejects_non_https_remote_endpoint(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    monkeypatch.setenv("AI_API_BASE_URL", "http://provider.example.com/v1")
    assert ai_provider.ai_provider_is_configured() is False


def test_provider_failure_returns_none_without_leaking_error(monkeypatch):
    import httpx

    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")

    def fail(*args, **kwargs):
        raise httpx.ConnectError("private provider detail")

    monkeypatch.setattr(ai_provider.httpx, "post", fail)
    assert ai_provider.enhance_profile_coaching(
        role="hirer", category=None, city=None, portfolio_count=0,
        organization_name="Studio",
    ) is None


class _FakeQuery:
    def filter_by(self, **kwargs):
        return self

    def first(self):
        return None

    def count(self):
        return 0


class _FakeDB:
    def query(self, *args):
        return _FakeQuery()


def test_external_profile_coach_requires_explicit_per_request_opt_in(monkeypatch):
    calls = []
    monkeypatch.setattr(
        routes_ai,
        "enhance_profile_coaching",
        lambda **facts: calls.append(facts) or ["Provider suggestion."],
    )
    user = SimpleNamespace(role="hirer", id=42)

    local_result = routes_ai.get_profile_coaching(
        use_external_ai=False, user=user, db=_FakeDB()
    )
    assert local_result["provider_enhanced"] is False
    assert local_result["engine"] == "jarvis-local-coach-v1"
    assert calls == []

    provider_result = routes_ai.get_profile_coaching(
        use_external_ai=True, user=user, db=_FakeDB()
    )
    assert provider_result["provider_enhanced"] is True
    assert provider_result["tips"] == ["Provider suggestion."]
    assert len(calls) == 1
