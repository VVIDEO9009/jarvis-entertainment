from datetime import datetime, timedelta, timezone

import pytest
from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import routes_auth
from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import PasswordResetCode, User
from app.security import create_access_token, hash_password


def _setup(monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    sent_codes = []
    generated_codes = iter([876543, 123456, 234567, 345678])
    monkeypatch.setattr(routes_auth.secrets, "randbelow", lambda _: next(generated_codes, 876543))
    monkeypatch.setattr(
        routes_auth,
        "_send_password_reset_email",
        lambda email, code: sent_codes.append((email, code)),
    )

    db = testing_session()
    db.add(User(
        full_name="Password Reset User",
        email="reset-user@example.com",
        password_hash=hash_password("OriginalPassword123!"),
        role="artist",
        is_active=True,
        email_verified=True,
        token_version=0,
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
    return TestClient(app), testing_session, engine, sent_codes


def _cleanup(client, engine):
    app.dependency_overrides.clear()
    client.close()
    Base.metadata.drop_all(bind=engine)
    engine.dispose()


def _request_code(client, email="reset-user@example.com"):
    return client.post("/api/v1/auth/request-password-reset", json={"email": email})


def test_password_reset_changes_password_and_revokes_old_jwt(monkeypatch):
    client, testing_session, engine, sent_codes = _setup(monkeypatch)
    try:
        db = testing_session()
        try:
            user = db.query(User).filter_by(email="reset-user@example.com").one()
            old_token = create_access_token(str(user.id), user.role, user.token_version)
        finally:
            db.close()

        requested = _request_code(client)
        assert requested.status_code == 200
        assert len(sent_codes) == 1
        email, code = sent_codes[0]
        assert email == "reset-user@example.com"

        db = testing_session()
        try:
            user = db.query(User).filter_by(email=email).one()
            record = db.query(PasswordResetCode).filter_by(user_id=user.id).one()
            assert record.code_hash != code
        finally:
            db.close()

        reset = client.post("/api/v1/auth/reset-password", json={
            "email": email,
            "code": code,
            "new_password": "NewStrongPassword456!",
        })
        assert reset.status_code == 200

        old_login = client.post("/api/v1/auth/login", json={
            "email": email,
            "password": "OriginalPassword123!",
        })
        assert old_login.status_code == 401
        new_login = client.post("/api/v1/auth/login", json={
            "email": email,
            "password": "NewStrongPassword456!",
        })
        assert new_login.status_code == 200

        db = testing_session()
        try:
            with pytest.raises(HTTPException) as exc:
                get_current_user(
                    HTTPAuthorizationCredentials(scheme="Bearer", credentials=old_token),
                    db,
                )
            assert exc.value.status_code == 401
            user = db.query(User).filter_by(email=email).one()
            assert user.token_version == 1
            assert db.query(PasswordResetCode).count() == 0
        finally:
            db.close()
    finally:
        _cleanup(client, engine)


def test_unknown_email_password_reset_is_generic_and_sends_nothing(monkeypatch):
    client, testing_session, engine, sent_codes = _setup(monkeypatch)
    try:
        response = _request_code(client, "unknown@example.com")
        assert response.status_code == 200
        assert "If the account is eligible" in response.json()["message"]
        assert sent_codes == []
    finally:
        _cleanup(client, engine)


def test_password_reset_rejects_expired_and_incorrect_codes(monkeypatch):
    client, testing_session, engine, sent_codes = _setup(monkeypatch)
    try:
        assert _request_code(client).status_code == 200
        email, code = sent_codes[0]

        for attempt in range(5):
            invalid = client.post("/api/v1/auth/reset-password", json={
                "email": email,
                "code": f"{attempt:06d}",
                "new_password": "AnotherStrongPassword789!",
            })
            assert invalid.status_code == 400

        locked = client.post("/api/v1/auth/reset-password", json={
            "email": email,
            "code": code,
            "new_password": "AnotherStrongPassword789!",
        })
        assert locked.status_code == 429
    finally:
        _cleanup(client, engine)


def test_password_reset_code_expiry(monkeypatch):
    client, testing_session, engine, sent_codes = _setup(monkeypatch)
    try:
        assert _request_code(client).status_code == 200
        email, code = sent_codes[0]

        db = testing_session()
        try:
            record = db.query(PasswordResetCode).one()
            record.expires_at = datetime.now(timezone.utc) - timedelta(seconds=1)
            db.commit()
        finally:
            db.close()

        expired = client.post("/api/v1/auth/reset-password", json={
            "email": email,
            "code": code,
            "new_password": "AnotherStrongPassword789!",
        })
        assert expired.status_code == 400
        db = testing_session()
        try:
            assert db.query(PasswordResetCode).count() == 0
        finally:
            db.close()
    finally:
        _cleanup(client, engine)
