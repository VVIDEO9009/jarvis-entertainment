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



def test_ai_status_enforces_persistent_per_user_request_limit(monkeypatch):
    from sqlalchemy import create_engine
    from sqlalchemy.orm import sessionmaker
    from sqlalchemy.pool import StaticPool

    from app import routes_ai
    from app.database import Base, get_db

    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    user = User(
        full_name="Rate Limit Artist",
        email="ai-rate-limit@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db = testing_session()
    db.add(user)
    db.commit()
    db.refresh(user)
    db.close()

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    monkeypatch.setattr(routes_ai, "AI_RATE_LIMIT_REQUESTS", 1)
    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: user
    try:
        with TestClient(app) as client:
            first = client.get("/api/v1/ai/status")
            second = client.get("/api/v1/ai/status")
        assert first.status_code == 200
        assert second.status_code == 429
        assert int(second.headers["retry-after"]) > 0
    finally:
        app.dependency_overrides.clear()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()



def test_ai_rate_limit_uses_separate_table_from_login_throttle():
    from app.models import AIRequestBucket, AuthLoginAttempt

    assert AIRequestBucket.__tablename__ == "ai_request_buckets"
    assert AuthLoginAttempt.__tablename__ == "auth_login_attempts"
    assert AIRequestBucket.__table__ is not AuthLoginAttempt.__table__


def test_ai_rate_limit_is_independent_per_user(monkeypatch):
    from fastapi import HTTPException
    from sqlalchemy import create_engine
    from sqlalchemy.orm import sessionmaker
    from sqlalchemy.pool import StaticPool

    from app import routes_ai
    from app.database import Base

    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    first_user = User(
        full_name="First Rate Limit Artist",
        email="first-ai-rate-limit@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    second_user = User(
        full_name="Second Rate Limit Artist",
        email="second-ai-rate-limit@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db = testing_session()
    db.add_all([first_user, second_user])
    db.commit()
    db.refresh(first_user)
    db.refresh(second_user)

    monkeypatch.setattr(routes_ai, "AI_RATE_LIMIT_REQUESTS", 1)
    try:
        routes_ai._enforce_ai_rate_limit(first_user, db)
        routes_ai._enforce_ai_rate_limit(second_user, db)
        try:
            routes_ai._enforce_ai_rate_limit(first_user, db)
            assert False, "The first user's second request should be rate limited."
        except HTTPException as exc:
            assert exc.status_code == 429
            assert int(exc.headers["Retry-After"]) > 0
    finally:
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
