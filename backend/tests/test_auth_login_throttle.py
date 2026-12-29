from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.main import app
from app.models import AuthLoginAttempt, User
from app.security import hash_password
from app.dependencies import get_current_user


def _client_and_session():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    db.add(User(
        full_name="Login Security Test",
        email="login-security@example.test",
        password_hash=hash_password("CorrectHorseBattery9!"),
        role="artist",
        is_active=True,
    ))
    db.commit()
    db.close()

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides.pop(get_current_user, None)
    return TestClient(app), testing_session, engine


def test_login_locks_after_five_failed_attempts_and_returns_retry_after():
    client, testing_session, engine = _client_and_session()
    try:
        for attempt in range(4):
            response = client.post("/api/v1/auth/login", json={
                "email": "login-security@example.test",
                "password": f"WrongPassword{attempt}!",
            })
            assert response.status_code == 401

        fifth = client.post("/api/v1/auth/login", json={
            "email": "login-security@example.test",
            "password": "StillWrongPassword!",
        })
        assert fifth.status_code == 429
        assert int(fifth.headers["Retry-After"]) > 0

        blocked = client.post("/api/v1/auth/login", json={
            "email": "login-security@example.test",
            "password": "CorrectHorseBattery9!",
        })
        assert blocked.status_code == 429

        db = testing_session()
        try:
            bucket = db.query(AuthLoginAttempt).one()
            assert bucket.failed_attempts == 5
            assert bucket.blocked_until is not None
        finally:
            db.close()
    finally:
        app.dependency_overrides.clear()
        client.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_successful_login_clears_failed_attempt_bucket():
    client, testing_session, engine = _client_and_session()
    try:
        for attempt in range(2):
            response = client.post("/api/v1/auth/login", json={
                "email": "login-security@example.test",
                "password": f"WrongPassword{attempt}!",
            })
            assert response.status_code == 401

        success = client.post("/api/v1/auth/login", json={
            "email": "login-security@example.test",
            "password": "CorrectHorseBattery9!",
        })
        assert success.status_code == 200
        assert success.json()["access_token"]

        db = testing_session()
        try:
            assert db.query(AuthLoginAttempt).count() == 0
        finally:
            db.close()
    finally:
        app.dependency_overrides.clear()
        client.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
