import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base
from app.models import User, WalletAccount, WalletLedgerEntry
from app.wallet_service import post_wallet_entry, wallet_balance_paise


@pytest.fixture
def db():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    Base.metadata.create_all(bind=engine)
    session = sessionmaker(bind=engine, autoflush=False, autocommit=False)()
    user = User(
        full_name="Wallet Test User",
        email="wallet-test@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    session.add(user)
    session.commit()
    session.refresh(user)
    try:
        yield session, user
    finally:
        session.close()
        Base.metadata.drop_all(bind=engine)


def test_wallet_ledger_uses_integer_paise_and_is_idempotent(db):
    session, user = db
    first = post_wallet_entry(
        session, user_id=user.id, entry_type="credit", amount_paise=12550,
        reference_type="test", reference_id="payment-1",
        idempotency_key="wallet-test-credit-1", description="Test credit",
    )
    session.commit()
    repeated = post_wallet_entry(
        session, user_id=user.id, entry_type="credit", amount_paise=12550,
        reference_type="test", reference_id="payment-1",
        idempotency_key="wallet-test-credit-1", description="Test credit",
    )
    assert repeated.id == first.id
    wallet = session.query(WalletAccount).filter_by(user_id=user.id).one()
    assert wallet_balance_paise(session, wallet.id) == 12550
    assert session.query(WalletLedgerEntry).count() == 1


def test_wallet_ledger_rejects_insufficient_debit(db):
    session, user = db
    with pytest.raises(ValueError, match="Insufficient wallet balance"):
        post_wallet_entry(
            session, user_id=user.id, entry_type="debit", amount_paise=1,
            reference_type="test", reference_id="debit-1",
            idempotency_key="wallet-test-debit-1", description="Should not post",
        )
    assert session.query(WalletLedgerEntry).count() == 0


def test_wallet_ledger_rejects_idempotency_key_reuse_for_different_amount(db):
    session, user = db
    post_wallet_entry(
        session, user_id=user.id, entry_type="credit", amount_paise=100,
        reference_type="test", reference_id="payment-2",
        idempotency_key="wallet-test-reused-key", description="First request",
    )
    session.commit()
    with pytest.raises(ValueError, match="different wallet entry"):
        post_wallet_entry(
            session, user_id=user.id, entry_type="credit", amount_paise=200,
            reference_type="test", reference_id="payment-2",
            idempotency_key="wallet-test-reused-key", description="Changed request",
        )
