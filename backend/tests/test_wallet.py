from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.main import app
from app.models import User, WalletAccount, WalletTransaction
from app.security import create_access_token


def _setup_wallet_test(monkeypatch):
    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    artist = User(full_name="Wallet Artist", email="wallet-artist@example.test", password_hash="test-hash", role="artist", is_active=True, email_verified=True, token_version=0)
    hirer = User(full_name="Wallet Hirer", email="wallet-hirer@example.test", password_hash="test-hash", role="hirer", is_active=True, email_verified=True, token_version=0)
    db.add_all([artist, hirer])
    db.commit()
    db.refresh(artist)
    db.refresh(hirer)
    ids = {"artist": artist.id, "hirer": hirer.id}
    tokens = {
        key: create_access_token(str(user.id), user.role, user.token_version)
        for key, user in [("artist", artist), ("hirer", hirer)]
    }
    db.close()

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    previous_get_db_override = app.dependency_overrides.get(get_db)
    app.dependency_overrides[get_db] = override_db
    client = TestClient(app)
    headers = {key: {"Authorization": f"Bearer {value}"} for key, value in tokens.items()}
    return client, engine, testing_session, ids, headers, previous_get_db_override


def _cleanup_wallet_test(client, engine, previous_get_db_override):
    if previous_get_db_override is None:
        app.dependency_overrides.pop(get_db, None)
    else:
        app.dependency_overrides[get_db] = previous_get_db_override
    client.close()
    Base.metadata.drop_all(bind=engine)
    engine.dispose()


def test_wallet_is_created_for_authenticated_user_and_balance_starts_at_zero(monkeypatch):
    client, engine, sessions, ids, headers, previous_get_db_override = _setup_wallet_test(monkeypatch)
    try:
        response = client.get("/api/v1/wallet", headers=headers["artist"])
        assert response.status_code == 200
        assert response.json()["currency"] == "INR"
        assert response.json()["balance_paise"] == 0
        verify = sessions()
        try:
            assert verify.query(WalletAccount).filter_by(user_id=ids["artist"]).count() == 1
        finally:
            verify.close()
    finally:
        _cleanup_wallet_test(client, engine, previous_get_db_override)


def test_wallet_balance_counts_only_posted_transactions_and_is_owner_scoped(monkeypatch):
    client, engine, sessions, ids, headers, previous_get_db_override = _setup_wallet_test(monkeypatch)
    try:
        own = client.get("/api/v1/wallet", headers=headers["artist"])
        other = client.get("/api/v1/wallet", headers=headers["hirer"])
        assert own.status_code == 200 and other.status_code == 200
        assert own.json()["id"] != other.json()["id"]

        db = sessions()
        try:
            wallet = db.query(WalletAccount).filter_by(user_id=ids["artist"]).one()
            db.add_all([
                WalletTransaction(wallet_id=wallet.id, direction="credit", amount_paise=12500, currency="INR", status="posted", idempotency_key="test-credit-001"),
                WalletTransaction(wallet_id=wallet.id, direction="debit", amount_paise=2500, currency="INR", status="posted", idempotency_key="test-debit-001"),
                WalletTransaction(wallet_id=wallet.id, direction="credit", amount_paise=50000, currency="INR", status="pending", idempotency_key="test-pending-001"),
            ])
            db.commit()
        finally:
            db.close()

        balance = client.get("/api/v1/wallet", headers=headers["artist"])
        assert balance.status_code == 200
        assert balance.json()["balance_paise"] == 10000
        own_transactions = client.get("/api/v1/wallet/transactions", headers=headers["artist"])
        other_transactions = client.get("/api/v1/wallet/transactions", headers=headers["hirer"])
        assert own_transactions.status_code == 200 and len(own_transactions.json()) == 3
        assert other_transactions.status_code == 200 and other_transactions.json() == []
    finally:
        _cleanup_wallet_test(client, engine, previous_get_db_override)


def test_wallet_transactions_enforce_safe_pagination_and_authentication(monkeypatch):
    client, engine, _, _, headers, previous_get_db_override = _setup_wallet_test(monkeypatch)
    try:
        assert client.get("/api/v1/wallet/transactions").status_code == 401
        assert client.get("/api/v1/wallet/transactions?limit=101", headers=headers["artist"]).status_code == 422
        assert client.get("/api/v1/wallet/transactions?offset=-1", headers=headers["artist"]).status_code == 422
    finally:
        _cleanup_wallet_test(client, engine, previous_get_db_override)
