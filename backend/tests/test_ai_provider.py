import json

import httpx

from app import ai_provider


class FakeResponse:
    def __init__(self, payload):
        self.payload = payload

    def raise_for_status(self):
        return None

    def json(self):
        return self.payload


def _candidate():
    return {
        "candidate_ref": 0,
        "artist_category": "Actor",
        "artist_city": "Ayodhya",
        "portfolio_count": 2,
        "casting_title": "Short film actor",
        "casting_category": "Actor",
        "casting_city": "Lucknow",
        # These values must never leave the application, even if accidentally passed.
        "artist_name": "Private Name",
        "email": "private@example.com",
        "phone": "9999999999",
        "bio": "Private biography",
        "application_message": "Private message",
    }


def test_matching_provider_disabled_without_credentials(monkeypatch):
    monkeypatch.delenv("AI_API_KEY", raising=False)
    monkeypatch.delenv("AI_MODEL", raising=False)
    called = []
    monkeypatch.setattr(ai_provider.httpx, "post", lambda *a, **k: called.append(True))
    assert ai_provider.enhance_casting_matches(
        context={}, candidates=[_candidate()]
    ) is None
    assert called == []


def test_matching_provider_requires_https_for_remote_host(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    monkeypatch.setenv("AI_API_BASE_URL", "http://provider.example/v1")
    assert ai_provider._provider_settings() is None


def test_matching_provider_sends_only_minimized_fields_and_validates_ids(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    monkeypatch.delenv("AI_API_BASE_URL", raising=False)
    captured = {}

    def fake_post(url, **kwargs):
        captured["url"] = url
        captured.update(kwargs)
        return FakeResponse({
            "choices": [{
                "message": {
                    "content": json.dumps({
                        "matches": [
                            {"candidate_ref": 0, "score": 87, "reasons": ["Category is relevant."]},
                            {"candidate_ref": 999, "score": 100, "reasons": ["Unknown candidate."]},
                            {"candidate_ref": 0, "score": 99, "reasons": ["Duplicate."]},
                        ]
                    })
                }
            }]
        })

    monkeypatch.setattr(ai_provider.httpx, "post", fake_post)
    result = ai_provider.enhance_casting_matches(
        context={"casting_title": "Short film call 9876543210 private@example.com", "casting_category": "Actor", "casting_city": "Lucknow"},
        candidates=[_candidate()],
    )
    assert result == [{
        "candidate_ref": 0,
        "score": 87,
        "reasons": ["Category is relevant."],
    }]
    assert captured["url"] == "https://api.openai.com/v1/chat/completions"
    assert captured["headers"]["Authorization"] == "Bearer test-secret"
    assert captured["timeout"].connect == 3.0
    assert captured["follow_redirects"] is False
    sent = captured["json"]["messages"][1]["content"]
    assert "Private Name" not in sent
    assert "private@example.com" not in sent
    assert "9999999999" not in sent
    assert "Private biography" not in sent
    assert "Private message" not in sent
    assert "artist_name" not in sent
    assert "email" not in sent
    assert "phone" not in sent
    assert "bio" not in sent
    assert "application_message" not in sent
    assert "9876543210" not in sent
    assert "private@example.com" not in sent


def test_matching_provider_failure_falls_back_without_leaking(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")

    def fail(*args, **kwargs):
        raise httpx.ConnectError("private provider error")

    monkeypatch.setattr(ai_provider.httpx, "post", fail)
    assert ai_provider.enhance_casting_matches(
        context={}, candidates=[_candidate()]
    ) is None


def test_matching_provider_rejects_malformed_scores(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    monkeypatch.setattr(
        ai_provider.httpx,
        "post",
        lambda *a, **k: FakeResponse({
            "choices": [{"message": {"content": '{"matches":[{"candidate_ref":0,"score":101,"reasons":["bad"]}]}'}}]
        }),
    )
    assert ai_provider.enhance_casting_matches(
        context={}, candidates=[_candidate()]
    ) is None
