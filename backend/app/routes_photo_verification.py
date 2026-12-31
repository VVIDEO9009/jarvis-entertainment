import re
from urllib.parse import urlsplit

from fastapi import APIRouter, Depends, HTTPException, Request, status
from pydantic import BaseModel, ConfigDict, Field, HttpUrl
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .admin_security import get_admin_user
from .models import PhotoVerification, UploadedMedia, User

router = APIRouter(prefix="/api/v1/photo-verification", tags=["photo verification"])

VERIFICATION_IMAGE_MIME_TYPES = {"image/jpeg", "image/png", "image/webp"}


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


def _validate_owned_upload(
    value: HttpUrl, request: Request, user: User, db: Session
) -> tuple[int, str]:
    """Accept only this app's authenticated media route for an upload owned by the artist."""
    parsed = urlsplit(str(value))
    if (
        parsed.scheme != request.url.scheme
        or parsed.netloc.lower() != request.url.netloc.lower()
        or parsed.query
        or parsed.fragment
    ):
        raise HTTPException(
            status_code=422,
            detail="Photo verification images must be uploaded to this account first.",
        )

    match = re.fullmatch(r"/api/v1/portfolio/uploads/([1-9][0-9]*)", parsed.path)
    if match is None:
        raise HTTPException(
            status_code=422,
            detail="Photo verification images must use an uploaded portfolio image.",
        )

    upload_id = int(match.group(1))
    media = db.query(UploadedMedia).filter_by(
        id=upload_id, owner_user_id=user.id
    ).first()
    if media is None:
        raise HTTPException(
            status_code=422,
            detail="The uploaded image was not found for this account.",
        )
    if media.mime_type not in VERIFICATION_IMAGE_MIME_TYPES:
        raise HTTPException(
            status_code=422,
            detail="Photo verification requires JPEG, PNG, or WEBP image uploads.",
        )
    canonical_url = str(request.base_url).rstrip("/") + parsed.path
    return upload_id, canonical_url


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
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")

    profile_upload_id, profile_photo_url = _validate_owned_upload(
        payload.profile_photo_url, request, user, db
    )
    selfie_upload_id, selfie_url = _validate_owned_upload(
        payload.selfie_url, request, user, db
    )
    if profile_upload_id == selfie_upload_id:
        raise HTTPException(
            status_code=422,
            detail="Profile photo and verification selfie must be different uploads.",
        )

    record = db.query(PhotoVerification).filter_by(user_id=user.id).first()
    if record is not None and record.status == "approved":
        raise HTTPException(status_code=409, detail="Photo verification is already approved.")
    if record is None:
        record = PhotoVerification(
            user_id=user.id,
            profile_photo_url=profile_photo_url,
            selfie_url=selfie_url,
            status="pending",
        )
        db.add(record)
    else:
        record.profile_photo_url = profile_photo_url
        record.selfie_url = selfie_url
        record.status = "pending"
        record.review_note = None
        record.reviewed_by = None
    db.commit()
    db.refresh(record)
    return record


@router.get("/admin/pending", response_model=list[PhotoVerificationResponse])
def list_pending_photo_verifications(
    admin: User = Depends(get_admin_user), db: Session = Depends(get_db)
):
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
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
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
