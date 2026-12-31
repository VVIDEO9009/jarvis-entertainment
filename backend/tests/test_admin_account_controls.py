"""Admin account controls must audit changes and revoke existing sessions."""
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import AdminAccountAction, User


def test_admin_account_status_changes_revoke_sessions_and_write_audit(monkeypatch):
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    admin = User(
        full_name="Admin",
        email="admin-controls@example.test",
        password_hash="test-hash",
        role="admin",
        is_active=True,
        token_version=0,
    )
    artist = User(
        full_name="Artist",
        email="artist-controls@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
        token_version=4,
    )
    db.add_all([admin, artist])
    db.commit()
    db.refresh(admin)
    db.refresh(artist)
    admin_id, artist_id = admin.id, artist.id
    db.close()

    current_user = {"value": admin}

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: current_user["value"]
    monkeypatch.setenv("ADMIN_USER_IDS", str(admin_id))

    try:
        with TestClient(app) as client:
            forbidden = client.get("/api/v1/admin/users")
            assert forbidden.status_code == 200

            suspended = client.patch(
                f"/api/v1/admin/users/{artist_id}/status",
                json={"is_active": False, "reason": "Repeated policy violations"},
            )
            assert suspended.status_code == 200
            assert suspended.json()["is_active"] is False

            with testing_session() as check_db:
                target = check_db.get(User, artist_id)
                assert target.token_version == 5
                action = check_db.query(AdminAccountAction).one()
                assert action.admin_user_id == admin_id
                assert action.target_user_id == artist_id
                assert action.action == "suspended"
                assert action.reason == "Repeated policy violations"

            inactive_repeat = client.patch(
                f"/api/v1/admin/users/{artist_id}/status",
                json={"is_active": False, "reason": "Repeated policy violations"},
            )
            assert inactive_repeat.status_code == 409

            self_change = client.patch(
                f"/api/v1/admin/users/{admin_id}/status",
                json={"is_active": False, "reason": "Self suspension"},
            )
            assert self_change.status_code == 404

            current_user["value"] = artist
            denied = client.get("/api/v1/admin/users")
            assert denied.status_code == 403

            current_user["value"] = admin
            reactivated = client.patch(
                f"/api/v1/admin/users/{artist_id}/status",
                json={"is_active": True, "reason": "Appeal accepted"},
            )
            assert reactivated.status_code == 200
            assert reactivated.json()["is_active"] is True

            with testing_session() as check_db:
                target = check_db.get(User, artist_id)
                assert target.token_version == 6
                actions = (
                    check_db.query(AdminAccountAction)
                    .filter_by(target_user_id=artist_id)
                    .order_by(AdminAccountAction.id.asc())
                    .all()
                )
                assert [item.action for item in actions] == ["suspended", "reactivated"]
    finally:
        app.dependency_overrides.clear()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
