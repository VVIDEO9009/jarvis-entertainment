"""Read-only wallet APIs. Credits/debits are reserved for verified server events."""
from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import User, WalletAccount, WalletLedgerEntry
from .wallet_service import wallet_balance_paise

router = APIRouter(prefix="/api/v1/wallet", tags=["wallet"])


@router.get("")
def get_wallet(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    wallet = db.query(WalletAccount).filter_by(user_id=user.id).first()
    if wallet is None:
        return {
            "currency": "INR",
            "balance_paise": 0,
            "balance_rupees": "0.00",
            "ledger_enabled": True,
            "payments_enabled": False,
        }
    balance = wallet_balance_paise(db, wallet.id)
    return {
        "currency": wallet.currency,
        "balance_paise": balance,
        "balance_rupees": f"{'-' if balance < 0 else ''}{abs(balance) // 100}.{abs(balance) % 100:02d}",
        "ledger_enabled": True,
        "payments_enabled": False,
    }


@router.get("/transactions")
def get_wallet_transactions(
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    wallet = db.query(WalletAccount).filter_by(user_id=user.id).first()
    if wallet is None:
        return {"items": [], "limit": limit, "offset": offset}
    entries = (
        db.query(WalletLedgerEntry)
        .filter_by(wallet_id=wallet.id)
        .order_by(WalletLedgerEntry.created_at.desc(), WalletLedgerEntry.id.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )
    return {
        "items": [
            {
                "id": entry.id,
                "type": entry.entry_type,
                "amount_paise": entry.amount_paise,
                "currency": wallet.currency,
                "reference_type": entry.reference_type,
                "reference_id": entry.reference_id,
                "description": entry.description,
                "created_at": entry.created_at.isoformat(),
            }
            for entry in entries
        ],
        "limit": limit,
        "offset": offset,
    }
