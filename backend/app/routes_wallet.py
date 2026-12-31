from datetime import datetime

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, ConfigDict
from sqlalchemy import case, func
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import User, WalletAccount, WalletTransaction

router = APIRouter(prefix="/api/v1/wallet", tags=["wallet"])


class WalletSummary(BaseModel):
    id: int
    currency: str
    balance_paise: int
    created_at: datetime


class WalletTransactionResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    direction: str
    amount_paise: int
    currency: str
    status: str
    provider: str | None
    provider_reference: str | None
    description: str | None
    created_at: datetime


def _get_or_create_wallet(db: Session, user: User) -> WalletAccount:
    wallet = db.query(WalletAccount).filter(WalletAccount.user_id == user.id).one_or_none()
    if wallet is not None:
        return wallet

    wallet = WalletAccount(user_id=user.id, currency="INR")
    db.add(wallet)
    try:
        db.commit()
    except IntegrityError:
        # A concurrent first request may have created the unique user wallet.
        db.rollback()
        wallet = db.query(WalletAccount).filter(WalletAccount.user_id == user.id).one_or_none()
        if wallet is None:
            raise HTTPException(status_code=503, detail="Wallet is temporarily unavailable.")
        return wallet
    db.refresh(wallet)
    return wallet


@router.get("", response_model=WalletSummary)
def get_wallet(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    wallet = _get_or_create_wallet(db, user)
    balance = db.query(
        func.coalesce(
            func.sum(
                case(
                    (WalletTransaction.direction == "credit", WalletTransaction.amount_paise),
                    else_=-WalletTransaction.amount_paise,
                )
            ),
            0,
        )
    ).filter(
        WalletTransaction.wallet_id == wallet.id,
        WalletTransaction.status == "posted",
    ).scalar()
    return WalletSummary(
        id=wallet.id,
        currency=wallet.currency,
        balance_paise=int(balance or 0),
        created_at=wallet.created_at,
    )


@router.get("/transactions", response_model=list[WalletTransactionResponse])
def list_wallet_transactions(
    limit: int = Query(default=25, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    wallet = _get_or_create_wallet(db, user)
    return (
        db.query(WalletTransaction)
        .filter(WalletTransaction.wallet_id == wallet.id)
        .order_by(WalletTransaction.created_at.desc(), WalletTransaction.id.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )
