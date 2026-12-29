from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app import routes_ai


def test_casting_brief_uses_local_path_without_explicit_external_consent(monkeypatch):
    monkeypatch.setattr(routes_ai, "_enforce_ai_rate_limit", lambda user, db: None)
    called = []

    def provider(**kwargs):
        called.append(kwargs)
        return {"suggested_title": "Provider title", "improved_description": "Provider description",
                "checklist": [], "fairness_notes": []}

    monkeypatch.setattr(routes_ai, "enhance_casting_brief", provider)
    payload = routes_ai.CastingBriefCoachInput(
        title="Actor for short film",
        category="Acting",
        description="Seeking an actor for an independent short film project.",
    )
    result = routes_ai.coach_casting_brief(payload, SimpleNamespace(role="hirer"))

    assert result["provider_enhanced"] is False
    assert result["engine"] == "jarvis-local-casting-coach-v1"
    assert called == []


def test_casting_brief_calls_provider_only_after_explicit_consent(monkeypatch):
    monkeypatch.setattr(routes_ai, "_enforce_ai_rate_limit", lambda user, db: None)
    captured = {}

    def provider(**kwargs):
        captured.update(kwargs)
        return {"suggested_title": "Actor for short film",
                "improved_description": "Seeking an actor for a short film.",
                "checklist": ["Add audition deadline."],
                "fairness_notes": ["Keep criteria role-related."]}

    monkeypatch.setattr(routes_ai, "enhance_casting_brief", provider)
    payload = routes_ai.CastingBriefCoachInput(
        title="Actor for short film",
        category="Acting",
        description="Seeking an actor for an independent short film project.",
        allow_external_ai=True,
    )
    result = routes_ai.coach_casting_brief(payload, SimpleNamespace(role="hirer"))

    assert result["provider_enhanced"] is True
    assert captured["title"] == "Actor for short film"
    assert "allow_external_ai" not in captured


def test_audition_preparation_uses_local_path_without_explicit_external_consent(monkeypatch):
    monkeypatch.setattr(routes_ai, "_enforce_ai_rate_limit", lambda user, db: None)
    called = []
    monkeypatch.setattr(
        routes_ai, "enhance_audition_preparation",
        lambda **kwargs: called.append(kwargs),
    )
    payload = routes_ai.AuditionPreparationInput(
        role_name="Lead",
        category="Acting",
        script_excerpt="I came here because I need the truth.",
        audition_format="Self-tape",
    )

    result = routes_ai.prepare_audition(payload, SimpleNamespace(role="artist"))

    assert result["provider_enhanced"] is False
    assert result["engine"] == "jarvis-local-audition-coach-v1"
    assert called == []


def test_audition_preparation_calls_provider_only_after_explicit_consent(monkeypatch):
    monkeypatch.setattr(routes_ai, "_enforce_ai_rate_limit", lambda user, db: None)
    captured = {}

    def provider(**kwargs):
        captured.update(kwargs)
        return {
            "role_understanding": "A character searching for the truth.",
            "preparation_plan": ["Mark the scene beats."],
            "practice_prompts": ["What does the character want?"],
            "performance_tips": ["Keep the intention clear."],
            "self_review_checklist": ["Check audio clarity."],
        }

    monkeypatch.setattr(routes_ai, "enhance_audition_preparation", provider)
    payload = routes_ai.AuditionPreparationInput(
        role_name="Lead",
        category="Acting",
        script_excerpt="I came here because I need the truth.",
        audition_format="Self-tape",
        allow_external_ai=True,
    )

    result = routes_ai.prepare_audition(payload, SimpleNamespace(role="artist"))

    assert result["provider_enhanced"] is True
    assert captured["script_excerpt"] == "I came here because I need the truth."
    assert "allow_external_ai" not in captured


@pytest.mark.parametrize(
    "payload,role,handler",
    [
        (
            routes_ai.CastingBriefCoachInput(
                title="Actor for short film", category="Acting",
                description="Seeking an actor for an independent short film project.",
            ),
            "artist",
            routes_ai.coach_casting_brief,
        ),
        (
            routes_ai.AuditionPreparationInput(
                role_name="Lead", category="Acting",
                script_excerpt="I came here because I need the truth.",
                audition_format="Self-tape",
            ),
            "hirer",
            routes_ai.prepare_audition,
        ),
    ],
)
def test_ai_workflows_enforce_account_role(payload, role, handler):
    with pytest.raises(HTTPException) as error:
        handler(payload, SimpleNamespace(role=role))
    assert error.value.status_code == 403
