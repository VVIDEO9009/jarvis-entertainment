import json

import pytest

from app import ai_provider


class FakeResponse:
    def __init__(self, payload):
        self.payload = payload

    def raise_for_status(self):
        pass

    def json(self):
        return self.payload


@pytest.mark.parametrize(
    "response_payload",
    [
        {},
        {"choices": []},
        {"choices": [{"message": {}}]},
        {"choices": [{"message": {"content": "not-json"}}]},
        {"choices": [{"message": {"content": "[]"}}]},
    ],
)
@pytest.mark.parametrize(
    "feature,call",
    [
        (
            "profile",
            lambda: ai_provider.enhance_profile_coaching(
                role="artist", category="Actor", city="Ayodhya", portfolio_count=1
            ),
        ),
        (
            "casting",
            lambda: ai_provider.enhance_casting_brief(
                title="Actor wanted",
                category="Acting",
                description="Seeking an actor for an independent short film.",
            ),
        ),
        (
            "audition",
            lambda: ai_provider.enhance_audition_preparation(
                role_name="Lead",
                category="Acting",
                script_excerpt="A short scene about a difficult choice.",
                audition_format="Self-tape",
            ),
        ),
    ],
)
def test_malformed_provider_responses_return_none_without_crashing(
    monkeypatch, response_payload, feature, call
):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    monkeypatch.setattr(
        ai_provider.httpx,
        "post",
        lambda *args, **kwargs: FakeResponse(response_payload),
    )

    assert call() is None


def test_profile_coaching_discards_invalid_or_oversized_items(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-secret")
    monkeypatch.setenv("AI_MODEL", "test-model")
    response = {
        "choices": [
            {
                "message": {
                    "content": json.dumps(
                        {"tips": [None, 7, " ", "x" * 181, "Add a clear showreel."]}
                    )
                }
            }
        ]
    }
    monkeypatch.setattr(
        ai_provider.httpx,
        "post",
        lambda *args, **kwargs: FakeResponse(response),
    )

    assert ai_provider.enhance_profile_coaching(
        role="artist", category="Actor", city="Ayodhya", portfolio_count=1
    ) == ["Add a clear showreel."]
