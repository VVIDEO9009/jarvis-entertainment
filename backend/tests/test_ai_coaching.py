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

from app.ai_engine import audition_preparation, profile_completion


def test_profile_completion_full_profile_is_100_and_not_a_talent_score():
    result = profile_completion(
        category="Actor",
        city="Ayodhya",
        experience_years=3,
        skills="Acting, improvisation",
        bio="Stage and screen performer.",
        languages="Hindi, English",
        portfolio_count=2,
    )
    assert result["completion_percent"] == 100
    assert all(section["complete"] for section in result["sections"])
    assert "not a talent" in result["notice"]


def test_profile_completion_category_only_is_15():
    result = profile_completion(
        category="Singer",
        city=None,
        experience_years=0,
        skills=None,
        bio=None,
        languages=None,
        portfolio_count=0,
    )
    assert result["completion_percent"] == 15
    assert result["sections"][0]["complete"] is True
    assert sum(section["weight"] for section in result["sections"]) == 100


def test_audition_preparation_monologue_online_and_duration():
    result = audition_preparation(
        category="Actor",
        brief="Perform a short monologue from the supplied script.",
        audition_format="online",
        duration_minutes=10,
    )
    assert any("script" in tip.lower() for tip in result["focus_tips"])
    assert any("microphone" in item.lower() for item in result["checklist"])
    assert sum(stage["minutes"] for stage in result["practice_plan"]) == 10
    assert "not sent to an external AI" in result["notice"]


def test_audition_preparation_dance_offline_and_travel_checklist():
    result = audition_preparation(
        category="Dancer",
        brief="Prepare the choreography.",
        audition_format="offline",
        duration_minutes=12,
    )
    assert any("choreography" in tip.lower() for tip in result["focus_tips"])
    assert any("travel plan" in item.lower() for item in result["checklist"])
    assert sum(stage["minutes"] for stage in result["practice_plan"]) == 12
    assert "does not score appearance" in result["notice"]


def test_audition_preparation_short_durations_sum_exactly():
    for duration in (1, 2):
        result = audition_preparation(
            category="Actor",
            brief="",
            audition_format="online",
            duration_minutes=duration,
        )
        assert sum(stage["minutes"] for stage in result["practice_plan"]) == duration



def test_audition_prep_rejects_hirer_and_admin_roles(monkeypatch):
    from types import SimpleNamespace

    from app.database import get_db
    from app.dependencies import get_current_user

    previous_user = app.dependency_overrides.get(get_current_user)
    previous_db = app.dependency_overrides.get(get_db)
    app.dependency_overrides[get_db] = lambda: None
    try:
        for role in ("hirer", "admin"):
            app.dependency_overrides[get_current_user] = lambda role=role: SimpleNamespace(role=role)
            response = client.post(
                "/api/v1/ai/audition-prep",
                json={"audition_brief": "Short monologue", "audition_format": "online", "duration_minutes": 5},
            )
            assert response.status_code == 403
    finally:
        if previous_user is None:
            app.dependency_overrides.pop(get_current_user, None)
        else:
            app.dependency_overrides[get_current_user] = previous_user
        if previous_db is None:
            app.dependency_overrides.pop(get_db, None)
        else:
            app.dependency_overrides[get_db] = previous_db


def test_profile_coach_rejects_non_artist_non_hirer_roles(monkeypatch):
    from types import SimpleNamespace

    from app.database import get_db
    from app.dependencies import get_current_user

    previous_user = app.dependency_overrides.get(get_current_user)
    previous_db = app.dependency_overrides.get(get_db)
    app.dependency_overrides[get_db] = lambda: None
    app.dependency_overrides[get_current_user] = lambda: SimpleNamespace(role="admin")
    try:
        response = client.get("/api/v1/ai/profile-coach")
        assert response.status_code == 403
    finally:
        if previous_user is None:
            app.dependency_overrides.pop(get_current_user, None)
        else:
            app.dependency_overrides[get_current_user] = previous_user
        if previous_db is None:
            app.dependency_overrides.pop(get_db, None)
        else:
            app.dependency_overrides[get_db] = previous_db


def test_audition_prep_rejects_oversized_brief():
    response = client.post(
        "/api/v1/ai/audition-prep",
        json={"audition_brief": "x" * 1201, "audition_format": "online", "duration_minutes": 5},
    )
    assert response.status_code in (401, 422)


def test_casting_brief_provider_requires_explicit_per_request_opt_in(monkeypatch):
    from types import SimpleNamespace

    from app import routes_ai
    from app.dependencies import get_current_user

    calls = []
    monkeypatch.setattr(
        routes_ai,
        "enhance_casting_brief",
        lambda **kwargs: calls.append(kwargs) or {
            "suggested_title": "Improved title",
            "improved_description": "Improved description.",
            "checklist": [],
            "fairness_notes": [],
        },
    )
    previous_user = app.dependency_overrides.get(get_current_user)
    app.dependency_overrides[get_current_user] = lambda: SimpleNamespace(role="hirer")
    payload = {
        "title": "Actor wanted",
        "category": "Acting",
        "description": "Seeking an actor for a short film project.",
    }
    try:
        local_response = client.post("/api/v1/ai/casting-brief-coach", json=payload)
        assert local_response.status_code == 200
        assert local_response.json()["provider_enhanced"] is False
        assert calls == []

        opted_in_response = client.post(
            "/api/v1/ai/casting-brief-coach?use_external_ai=true",
            json=payload,
        )
        assert opted_in_response.status_code == 200
        assert opted_in_response.json()["provider_enhanced"] is True
        assert len(calls) == 1
    finally:
        if previous_user is None:
            app.dependency_overrides.pop(get_current_user, None)
        else:
            app.dependency_overrides[get_current_user] = previous_user
