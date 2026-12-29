from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, ConfigDict, Field, HttpUrl
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import PhotoVerification, User

router = APIRouter(prefix="/api/v1/photo-verification", tags=["photo verification"])


class PhotoVerificationSubmit(BaseModel):
    profile_photo_url: HttpUrl
    selfie_url: HttpUrl


class PhotoVerificationResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    profile_photo_url: str
    selfie_url: str
    status: str
    review_note: str | None


class PhotoVerificationReview(BaseModel):
    decision: str = Field(pattern="^(approved|rejected)$")
    review_note: str | None = Field(default=None, max_length=500)


def require_admin(user: User) -> None:
    if user.role != "admin":
        raise HTTPException(status_code=403, detail="Admin access required.")


@router.get("/me", response_model=PhotoVerificationResponse)
def get_my_photo_verification(
    user: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    record = db.query(PhotoVerification).filter_by(user_id=user.id).first()
    if record is None:
        raise HTTPException(status_code=404, detail="Photo verification not submitted.")
    return record


@router.post("", response_model=PhotoVerificationResponse, status_code=status.HTTP_201_CREATED)
def submit_photo_verification(
    payload: PhotoVerificationSubmit,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    record = db.query(PhotoVerification).filter_by(user_id=user.id).first()
    if record is not None and record.status == "approved":
        raise HTTPException(status_code=409, detail="Photo verification is already approved.")
    if record is None:
        record = PhotoVerification(
            user_id=user.id,
            profile_photo_url=str(payload.profile_photo_url),
            selfie_url=str(payload.selfie_url),
            status="pending",
        )
        db.add(record)
    else:
        record.profile_photo_url = str(payload.profile_photo_url)
        record.selfie_url = str(payload.selfie_url)
        record.status = "pending"
        record.review_note = None
        record.reviewed_by = None
    db.commit()
    db.refresh(record)
    return record


@router.get("/admin/pending", response_model=list[PhotoVerificationResponse])
def list_pending_photo_verifications(
    admin: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    require_admin(admin)
    return (
        db.query(PhotoVerification)
        .filter_by(status="pending")
        .order_by(PhotoVerification.id.asc())
        .all()
    )


@router.patch("/admin/{verification_id}", response_model=PhotoVerificationResponse)
def review_photo_verification(
    verification_id: int,
    payload: PhotoVerificationReview,
    admin: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_admin(admin)
    record = db.get(PhotoVerification, verification_id)
    if record is None:
        raise HTTPException(status_code=404, detail="Verification request not found.")
    if record.status != "pending":
        raise HTTPException(status_code=409, detail="Only pending requests can be reviewed.")
    record.status = payload.decision
    record.review_note = payload.review_note.strip() if payload.review_note else None
    record.reviewed_by = admin.id
    db.commit()
    db.refresh(record)
    return record
