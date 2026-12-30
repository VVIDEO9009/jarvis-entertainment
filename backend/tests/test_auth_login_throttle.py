from datetime import datetime, timedelta, timezone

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
        email="login-security@example.com",
        password_hash=hash_password("CorrectHorseBattery9!"),
        role="artist",
        is_active=True,
        email_verified=True,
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
                "email": "login-security@example.com",
                "password": f"WrongPassword{attempt}!",
            })
            assert response.status_code == 401

        fifth = client.post("/api/v1/auth/login", json={
            "email": "login-security@example.com",
            "password": "StillWrongPassword!",
        })
        assert fifth.status_code == 429
        assert int(fifth.headers["Retry-After"]) > 0

        blocked = client.post("/api/v1/auth/login", json={
            "email": "login-security@example.com",
            "password": "CorrectHorseBattery9!",
        })
        assert blocked.status_code == 429

        db = testing_session()
        try:
            buckets = db.query(AuthLoginAttempt).all()
            assert len(buckets) == 2
            assert any(bucket.failed_attempts == 5 and bucket.blocked_until is not None for bucket in buckets)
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
                "email": "login-security@example.com",
                "password": f"WrongPassword{attempt}!",
            })
            assert response.status_code == 401

        success = client.post("/api/v1/auth/login", json={
            "email": "login-security@example.com",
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



def test_account_limit_cannot_be_bypassed_by_rotating_source_ip():
    client, testing_session, engine = _client_and_session()
    try:
        for attempt in range(5):
            source = TestClient(app, client=(f"198.51.100.{attempt + 1}", 12345))
            try:
                response = source.post("/api/v1/auth/login", json={
                    "email": "login-security@example.com",
                    "password": f"WrongPassword{attempt}!",
                })
                assert response.status_code == (429 if attempt == 4 else 401)
            finally:
                source.close()

        another_ip = TestClient(app, client=("203.0.113.99", 12345))
        try:
            blocked = another_ip.post("/api/v1/auth/login", json={
                "email": "login-security@example.com",
                "password": "CorrectHorseBattery9!",
            })
            assert blocked.status_code == 429
        finally:
            another_ip.close()
    finally:
        app.dependency_overrides.clear()
        client.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_unknown_emails_share_ip_limit_without_creating_account_buckets():
    client, testing_session, engine = _client_and_session()
    try:
        for attempt in range(30):
            response = client.post("/api/v1/auth/login", json={
                "email": f"unknown-{attempt}@example.com",
                "password": "WrongPassword!",
            })
            assert response.status_code == (429 if attempt == 29 else 401)

        db = testing_session()
        try:
            assert db.query(AuthLoginAttempt).count() == 1
        finally:
            db.close()
    finally:
        app.dependency_overrides.clear()
        client.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_many_known_accounts_from_one_ip_share_the_ip_limit():
    client, testing_session, engine = _client_and_session()
    try:
        password_hash = hash_password("CorrectHorseBattery9!")
        db = testing_session()
        try:
            db.add_all([
                User(
                    full_name=f"Known Account {index}",
                    email=f"known-{index}@example.com",
                    password_hash=password_hash,
                    role="artist",
                    is_active=True,
                    email_verified=True,
                )
                for index in range(29)
            ])
            db.commit()
        finally:
            db.close()

        emails = ["login-security@example.com"] + [
            f"known-{index}@example.com" for index in range(29)
        ]
        for attempt, email in enumerate(emails):
            response = client.post("/api/v1/auth/login", json={
                "email": email,
                "password": "WrongPassword!",
            })
            assert response.status_code == (429 if attempt == 29 else 401)

        db = testing_session()
        try:
            buckets = db.query(AuthLoginAttempt).all()
            assert len(buckets) == 31
            assert sum(bucket.failed_attempts == 30 and bucket.blocked_until is not None
                       for bucket in buckets) == 1
        finally:
            db.close()
    finally:
        app.dependency_overrides.clear()
        client.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_expired_login_buckets_are_removed_during_request():
    client, testing_session, engine = _client_and_session()
    try:
        db = testing_session()
        try:
            db.add(AuthLoginAttempt(
                bucket_key="a" * 64,
                window_started_at=datetime.now(timezone.utc) - timedelta(hours=1),
                failed_attempts=4,
                blocked_until=datetime.now(timezone.utc) - timedelta(minutes=45),
            ))
            db.commit()
        finally:
            db.close()

        response = client.post("/api/v1/auth/login", json={
            "email": "login-security@example.com",
            "password": "WrongPassword!",
        })
        assert response.status_code == 401

        db = testing_session()
        try:
            assert db.query(AuthLoginAttempt).filter_by(bucket_key="a" * 64).count() == 0
            assert db.query(AuthLoginAttempt).count() == 2
        finally:
            db.close()
    finally:
        app.dependency_overrides.clear()
        client.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
