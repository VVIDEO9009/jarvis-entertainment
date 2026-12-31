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


def test_provider_rejects_credentials_query_and_fragment_in_base_url(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    for url in (
        "https://user:password@provider.example/v1",
        "https://provider.example/v1?token=secret",
        "https://provider.example/v1#fragment",
    ):
        monkeypatch.setenv("AI_API_BASE_URL", url)
        assert ai_provider._provider_settings() is None


def test_provider_bounds_candidate_count_fields_and_portfolio_count(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    monkeypatch.delenv("AI_API_BASE_URL", raising=False)
    captured = {}

    def fake_post(_url, **kwargs):
        captured.update(kwargs)
        return FakeResponse({"choices": [{"message": {"content": '{"matches":[{"candidate_ref":0,"score":50,"reasons":["ok"]}]}'}}]})

    monkeypatch.setattr(ai_provider.httpx, "post", fake_post)
    candidates = []
    for index in range(60):
        item = _candidate()
        item["candidate_ref"] = index
        item["artist_category"] = "A" * 200
        item["portfolio_count"] = 999999
        candidates.append(item)

    result = ai_provider.enhance_casting_matches(context={}, candidates=candidates)
    assert result[0]["candidate_ref"] == 0
    sent = json.loads(captured["json"]["messages"][1]["content"])
    assert len(sent["candidates"]) == 50
    assert len(sent["candidates"][0]["artist_category"]) == 80
    assert sent["candidates"][0]["public_portfolio_sample_count"] == 1000


def test_provider_skips_invalid_and_duplicate_candidate_references(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    captured = {}

    def fake_post(_url, **kwargs):
        captured.update(kwargs)
        return FakeResponse({"choices": [{"message": {"content": '{"matches":[{"candidate_ref":4,"score":55,"reasons":["ok"]}]}'}}]})

    monkeypatch.setattr(ai_provider.httpx, "post", fake_post)
    candidates = [
        dict(_candidate(), candidate_ref=-1),
        dict(_candidate(), candidate_ref="bad"),
        dict(_candidate(), candidate_ref=4),
        dict(_candidate(), candidate_ref=4),
    ]
    result = ai_provider.enhance_casting_matches(context={}, candidates=candidates)
    sent = json.loads(captured["json"]["messages"][1]["content"])
    assert [item["candidate_ref"] for item in sent["candidates"]] == [4]
    assert result == [{"candidate_ref": 4, "score": 55, "reasons": ["ok"]}]


def test_provider_limits_reasons_and_falls_back_for_empty_candidates(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    monkeypatch.setattr(
        ai_provider.httpx,
        "post",
        lambda *a, **k: FakeResponse({
            "choices": [{"message": {"content": json.dumps({
                "matches": [{
                    "candidate_ref": 0,
                    "score": 60,
                    "reasons": ["x" * 200, "first", "second", "third", "fourth"],
                }]
            })}}],
        }),
    )
    result = ai_provider.enhance_casting_matches(context={}, candidates=[_candidate()])
    assert result == [{
        "candidate_ref": 0,
        "score": 60,
        "reasons": ["first", "second", "third"],
    }]
    assert ai_provider.enhance_casting_matches(context={}, candidates=[]) is None



def test_casting_brief_provider_redacts_contacts_and_validates_response(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    monkeypatch.delenv("AI_API_BASE_URL", raising=False)
    captured = {}

    def fake_post(_url, **kwargs):
        captured.update(kwargs)
        return FakeResponse({"choices": [{"message": {"content": json.dumps({
            "suggested_title": "Short Film Actor",
            "improved_description": "Seeking an actor for a short film.",
            "checklist": ["Add audition deadline."],
            "fairness_notes": ["Use role-related criteria."],
        })}}]})

    monkeypatch.setattr(ai_provider.httpx, "post", fake_post)
    result = ai_provider.enhance_casting_brief(
        title="Actor wanted",
        category="Acting",
        description="Contact producer@example.com or 9876543210. Seeking an actor.",
        city="Ayodhya",
    )
    assert result["suggested_title"] == "Short Film Actor"
    sent = captured["json"]["messages"][1]["content"]
    assert "producer@example.com" not in sent
    assert "9876543210" not in sent
    assert "[contact removed]" in sent
    assert "[phone removed]" in sent
    assert captured["follow_redirects"] is False
    assert captured["timeout"].connect == 3.0


def test_casting_brief_provider_disabled_without_credentials(monkeypatch):
    monkeypatch.delenv("AI_API_KEY", raising=False)
    monkeypatch.delenv("AI_MODEL", raising=False)
    assert ai_provider.enhance_casting_brief(
        title="Actor wanted", category="Acting",
        description="Seeking an actor for a short film project.",
    ) is None


def test_casting_brief_provider_rejects_malformed_response(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    monkeypatch.setattr(
        ai_provider.httpx, "post",
        lambda *a, **k: FakeResponse({"choices": [{"message": {"content": '{"suggested_title": "Missing description"}'}}]}),
    )
    assert ai_provider.enhance_casting_brief(
        title="Actor wanted", category="Acting",
        description="Seeking an actor for a short film project.",
    ) is None
