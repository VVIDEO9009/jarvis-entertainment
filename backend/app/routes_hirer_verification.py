from datetime import datetime
import re
from urllib.parse import urlparse

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, ConfigDict, Field, field_validator
from sqlalchemy.orm import Session

from .admin_security import get_admin_user
from .database import get_db
from .dependencies import get_current_user
from .models import HirerProfile, HirerVerification, User

router = APIRouter(prefix="/api/v1/hirer-verification", tags=["hirer verification"])


class HirerVerificationSubmit(BaseModel):
    organization_name: str = Field(min_length=2, max_length=160)
    organization_type: str = Field(min_length=2, max_length=100)
    website_url: str | None = Field(default=None, max_length=500)
    public_registration_reference: str | None = Field(default=None, min_length=3, max_length=100)

    @field_validator("website_url")
    @classmethod
    def require_https_website(cls, value):
        if value is None or not value.strip():
            return None
        parsed = urlparse(value.strip())
        if parsed.scheme != "https" or not parsed.netloc:
            raise ValueError("Organization website must be a valid HTTPS URL.")
        return value.strip()

    @field_validator("public_registration_reference")
    @classmethod
    def reject_private_identity_numbers(cls, value):
        if value is None:
            return None
        cleaned = value.strip()
        # Reject common spaced/hyphenated Aadhaar and PAN formats too; do not
        # let formatting turn private identity data into an accepted reference.
        compact = re.sub(r"[\s-]+", "", cleaned)
        if re.fullmatch(r"\d{12}", compact) or re.fullmatch(r"[A-Za-z]{5}\d{4}[A-Za-z]", compact):
            raise ValueError("Do not submit Aadhaar or PAN numbers. Use only a public organization registration reference.")
        return cleaned or None


class HirerVerificationResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    organization_name: str
    organization_type: str
    website_url: str | None
    public_registration_reference: str | None
    status: str
    review_note: str | None
    reviewed_by: int | None
    created_at: datetime
    updated_at: datetime


class HirerVerificationReview(BaseModel):
    decision: str = Field(pattern="^(approved|rejected)$")
    review_note: str | None = Field(default=None, max_length=500)


def require_hirer(user: User):
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")


@router.get("/me", response_model=HirerVerificationResponse)
def get_my_hirer_verification(
    user: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    require_hirer(user)
    record = db.query(HirerVerification).filter_by(user_id=user.id).first()
    if record is None:
        raise HTTPException(status_code=404, detail="Hirer verification not submitted.")
    return record


@router.post("", response_model=HirerVerificationResponse, status_code=status.HTTP_201_CREATED)
def submit_hirer_verification(
    payload: HirerVerificationSubmit,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_hirer(user)
    record = db.query(HirerVerification).filter_by(user_id=user.id).first()
    if record is not None and record.status == "approved":
        raise HTTPException(status_code=409, detail="Hirer verification is already approved.")

    profile = db.query(HirerProfile).filter_by(user_id=user.id).first()
    if profile is not None:
        profile.organization_name = payload.organization_name.strip()
        profile.organization_type = payload.organization_type.strip()

    values = {
        "organization_name": payload.organization_name.strip(),
        "organization_type": payload.organization_type.strip(),
        "website_url": payload.website_url,
        "public_registration_reference": (
            payload.public_registration_reference.strip()
            if payload.public_registration_reference else None
        ),
        "status": "pending",
        "review_note": None,
        "reviewed_by": None,
    }
    if record is None:
        record = HirerVerification(user_id=user.id, **values)
        db.add(record)
    else:
        for key, value in values.items():
            setattr(record, key, value)
    db.commit()
    db.refresh(record)
    return record


@router.get("/admin/pending", response_model=list[HirerVerificationResponse])
def list_pending_hirer_verifications(
    admin: User = Depends(get_admin_user), db: Session = Depends(get_db)
):
    return (
        db.query(HirerVerification)
        .filter_by(status="pending")
        .order_by(HirerVerification.created_at.asc())
        .limit(100)
        .all()
    )


@router.patch("/admin/{verification_id}", response_model=HirerVerificationResponse)
def review_hirer_verification(
    verification_id: int,
    payload: HirerVerificationReview,
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    record = db.get(HirerVerification, verification_id)
    if record is None:
        raise HTTPException(status_code=404, detail="Hirer verification request not found.")
    if record.status != "pending":
        raise HTTPException(status_code=409, detail="Only pending requests can be reviewed.")
    record.status = payload.decision
    record.review_note = payload.review_note.strip() if payload.review_note else None
    record.reviewed_by = admin.id
    db.commit()
    db.refresh(record)
    return record
