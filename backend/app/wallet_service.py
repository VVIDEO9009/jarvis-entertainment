"""Safe, provider-neutral wallet ledger primitives.

All amounts are integer paise. Only trusted payment/webhook code should call
post_wallet_entry; client-facing APIs are deliberately read-only until a
payment provider and merchant verification are configured.
"""
from sqlalchemy import func
from sqlalchemy.orm import Session

from .models import WalletAccount, WalletLedgerEntry


def wallet_balance_paise(db: Session, wallet_id: int) -> int:
    credits = db.query(func.coalesce(func.sum(WalletLedgerEntry.amount_paise), 0)).filter(
        WalletLedgerEntry.wallet_id == wallet_id,
        WalletLedgerEntry.entry_type == "credit",
    ).scalar()
    debits = db.query(func.coalesce(func.sum(WalletLedgerEntry.amount_paise), 0)).filter(
        WalletLedgerEntry.wallet_id == wallet_id,
        WalletLedgerEntry.entry_type == "debit",
    ).scalar()
    return int(credits or 0) - int(debits or 0)


def post_wallet_entry(
    db: Session, *, user_id: int, entry_type: str, amount_paise: int,
    reference_type: str, reference_id: str, idempotency_key: str, description: str,
) -> WalletLedgerEntry:
    """Append a single idempotent credit/debit; caller owns commit/rollback."""
    if entry_type not in {"credit", "debit"}:
        raise ValueError("Wallet entry type must be credit or debit.")
    if isinstance(amount_paise, bool) or not isinstance(amount_paise, int) or amount_paise <= 0:
        raise ValueError("Wallet amount must be a positive integer number of paise.")
    if not idempotency_key or len(idempotency_key) > 120:
        raise ValueError("A valid idempotency key is required.")

    existing = db.query(WalletLedgerEntry).filter_by(idempotency_key=idempotency_key).first()
    if existing:
        same_request = (
            existing.entry_type == entry_type
            and existing.amount_paise == amount_paise
            and existing.reference_type == reference_type
            and existing.reference_id == reference_id
            and db.query(WalletAccount.id).filter_by(
                id=existing.wallet_id, user_id=user_id
            ).first() is not None
        )
        if not same_request:
            raise ValueError("Idempotency key was already used for a different wallet entry.")
        return existing

    wallet = db.query(WalletAccount).filter_by(user_id=user_id).with_for_update().first()
    if wallet is None:
        wallet = WalletAccount(user_id=user_id, currency="INR")
        db.add(wallet)
        db.flush()

    if entry_type == "debit" and wallet_balance_paise(db, wallet.id) < amount_paise:
        raise ValueError("Insufficient wallet balance.")

    entry = WalletLedgerEntry(
        wallet_id=wallet.id,
        entry_type=entry_type,
        amount_paise=amount_paise,
        reference_type=reference_type[:40],
        reference_id=reference_id[:120],
        idempotency_key=idempotency_key,
        description=description[:240],
    )
    db.add(entry)
    db.flush()
    return entry
