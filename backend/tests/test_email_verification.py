from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import routes_auth
from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import EmailVerificationCode, User


def _setup(monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    sent_codes = []
    generated_codes = iter([987654, 123456, 234567, 345678])
    monkeypatch.setattr(
        routes_auth.secrets,
        "randbelow",
        lambda _: next(generated_codes, 987654),
    )
    monkeypatch.setattr(
        routes_auth,
        "_send_verification_email",
        lambda email, code: sent_codes.append((email, code)),
    )

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides.pop(get_current_user, None)
    return TestClient(app), testing_session, engine, sent_codes


def _register(client, email="new-artist@example.com"):
    return client.post("/api/v1/auth/register/artist", json={
        "full_name": "New Artist",
        "email": email,
        "password": "StrongPassword123!",
        "phone": None,
        "category": "Actor",
        "city": "Ayodhya",
    })


def _cleanup(client, engine):
    app.dependency_overrides.clear()
    client.close()
    Base.metadata.drop_all(bind=engine)
    engine.dispose()


def test_registration_requires_email_verification_and_then_returns_token(monkeypatch):
    client, testing_session, engine, sent_codes = _setup(monkeypatch)
    try:
        response = _register(client)
        assert response.status_code == 201
        assert response.json()["email"] == "new-artist@example.com"
        assert "access_token" not in response.json()
        assert len(sent_codes) == 1

        email, code = sent_codes[0]
        assert email == "new-artist@example.com"

        db = testing_session()
        try:
            user = db.query(User).filter_by(email=email).one()
            record = db.query(EmailVerificationCode).filter_by(user_id=user.id).one()
            assert user.email_verified is False
            assert record.code_hash != code
            assert record.attempts == 0
        finally:
            db.close()

        blocked_login = client.post("/api/v1/auth/login", json={
            "email": email,
            "password": "StrongPassword123!",
        })
        assert blocked_login.status_code == 403

        verified = client.post("/api/v1/auth/verify-email", json={
            "email": email,
            "code": code,
        })
        assert verified.status_code == 200
        assert verified.json()["access_token"]

        login = client.post("/api/v1/auth/login", json={
            "email": email,
            "password": "StrongPassword123!",
        })
        assert login.status_code == 200
    finally:
        _cleanup(client, engine)


def test_invalid_otp_is_limited_and_does_not_verify_account(monkeypatch):
    client, testing_session, engine, sent_codes = _setup(monkeypatch)
    try:
        response = _register(client)
        assert response.status_code == 201
        email, _ = sent_codes[0]

        for attempt in range(5):
            invalid = client.post("/api/v1/auth/verify-email", json={
                "email": email,
                "code": f"{attempt:06d}",
            })
            assert invalid.status_code == 400

        locked = client.post("/api/v1/auth/verify-email", json={
            "email": email,
            "code": sent_codes[0][1],
        })
        assert locked.status_code == 429

        db = testing_session()
        try:
            user = db.query(User).filter_by(email=email).one()
            assert user.email_verified is False
            record = db.query(EmailVerificationCode).filter_by(user_id=user.id).one()
            assert record.attempts == 5
        finally:
            db.close()
    finally:
        _cleanup(client, engine)


def test_expired_otp_is_rejected_and_removed(monkeypatch):
    client, testing_session, engine, sent_codes = _setup(monkeypatch)
    try:
        response = _register(client)
        assert response.status_code == 201
        email, code = sent_codes[0]

        db = testing_session()
        try:
            record = db.query(EmailVerificationCode).one()
            record.expires_at = datetime.now(timezone.utc) - timedelta(seconds=1)
            db.commit()
        finally:
            db.close()

        expired = client.post("/api/v1/auth/verify-email", json={
            "email": email,
            "code": code,
        })
        assert expired.status_code == 400

        db = testing_session()
        try:
            assert db.query(EmailVerificationCode).count() == 0
        finally:
            db.close()
    finally:
        _cleanup(client, engine)


def test_resend_respects_cooldown_and_rotates_expired_delivery(monkeypatch):
    client, testing_session, engine, sent_codes = _setup(monkeypatch)
    try:
        response = _register(client)
        assert response.status_code == 201
        email, first_code = sent_codes[0]

        immediate = client.post("/api/v1/auth/resend-verification", json={"email": email})
        assert immediate.status_code == 200
        assert len(sent_codes) == 1

        db = testing_session()
        try:
            record = db.query(EmailVerificationCode).one()
            record.last_sent_at = datetime.now(timezone.utc) - timedelta(seconds=61)
            db.commit()
        finally:
            db.close()

        resent = client.post("/api/v1/auth/resend-verification", json={"email": email})
        assert resent.status_code == 200
        assert len(sent_codes) == 2
        assert sent_codes[1][1] != first_code

        old_code = client.post("/api/v1/auth/verify-email", json={
            "email": email,
            "code": first_code,
        })
        assert old_code.status_code == 400
        new_code = client.post("/api/v1/auth/verify-email", json={
            "email": email,
            "code": sent_codes[1][1],
        })
        assert new_code.status_code == 200
    finally:
        _cleanup(client, engine)


def test_verification_requests_are_rate_limited_per_source_ip(monkeypatch):
    client, testing_session, engine, sent_codes = _setup(monkeypatch)
    try:
        for attempt in range(10):
            response = client.post("/api/v1/auth/resend-verification", json={
                "email": f"unknown-{attempt}@example.com",
            })
            assert response.status_code == (429 if attempt == 9 else 200)
    finally:
        _cleanup(client, engine)
