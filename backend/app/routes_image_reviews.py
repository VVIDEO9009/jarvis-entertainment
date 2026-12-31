from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from fastapi.responses import Response
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from .admin_security import get_admin_user
from .database import get_db
from .dependencies import get_current_user
from .models import PortfolioImageReview, UploadedMedia, User
from .media_storage import MediaStorageError, get_media_storage

portfolio_router = APIRouter(prefix="/api/v1/portfolio/image-reviews", tags=["portfolio image reviews"])
admin_router = APIRouter(prefix="/api/v1/admin/image-reviews", tags=["admin image reviews"])


class ArtistImageAppeal(BaseModel):
    reason: str = Field(min_length=10, max_length=1000)


class AdminImageReviewDecision(BaseModel):
    decision: str = Field(pattern="^(approved|rejected)$")
    review_note: str | None = Field(default=None, max_length=500)


def _review_response(review: PortfolioImageReview, base_url: str | None = None):
    media_url = None
    if review.status == "approved" and review.uploaded_media_id:
        if base_url:
            media_url = base_url.rstrip("/") + f"/api/v1/portfolio/uploads/{review.uploaded_media_id}"
    return {
        "id": review.id,
        "status": review.status,
        "detected_categories": [v for v in review.detected_categories.split(",") if v],
        "review_note": review.review_note,
        "appeal_status": review.appeal_status,
        "appeal_review_note": review.appeal_review_note,
        "media_url": media_url,
        "created_at": review.created_at,
    }


@portfolio_router.get("/mine")
def list_my_image_reviews(
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role not in {"artist", "hirer"}:
        raise HTTPException(status_code=403, detail="Member account required.")
    rows = (
        db.query(PortfolioImageReview)
        .filter_by(owner_user_id=user.id)
        .order_by(PortfolioImageReview.created_at.desc())
        .limit(100)
        .all()
    )
    return [_review_response(row, str(request.base_url)) for row in rows]


@portfolio_router.post("/{review_id}/appeal", status_code=status.HTTP_202_ACCEPTED)
def appeal_image_review(
    review_id: int,
    payload: ArtistImageAppeal,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role not in {"artist", "hirer"}:
        raise HTTPException(status_code=403, detail="Member account required.")
    review = db.query(PortfolioImageReview).filter_by(
        id=review_id, owner_user_id=user.id
    ).first()
    if review is None:
        raise HTTPException(status_code=404, detail="Image review not found.")
    if review.status != "rejected":
        raise HTTPException(status_code=409, detail="Only rejected images can be appealed.")
    if review.appeal_reason is not None:
        raise HTTPException(status_code=409, detail="An appeal has already been submitted.")
    review.appeal_reason = payload.reason.strip()
    review.appeal_status = "pending"
    review.status = "appeal_pending"
    db.commit()
    db.refresh(review)
    return {"id": review.id, "status": review.status, "appeal_status": review.appeal_status}


@admin_router.get("")
def list_image_reviews(
    review_status: str = Query(default="pending", alias="status", pattern="^(pending|appeal_pending|rejected|approved|all)$"),
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    query = db.query(PortfolioImageReview)
    if review_status != "all":
        query = query.filter(PortfolioImageReview.status == review_status)
    rows = query.order_by(PortfolioImageReview.created_at.asc()).offset(offset).limit(limit).all()
    return [
        {
            **_review_response(row),
            "owner_user_id": row.owner_user_id,
            "artist_name": (db.get(User, row.owner_user_id).full_name if db.get(User, row.owner_user_id) else "Unavailable account"),
            "appeal_reason": row.appeal_reason,
            "image_url": f"/api/v1/admin/image-reviews/{row.id}/image",
        }
        for row in rows
    ]


@admin_router.get("/{review_id}/image")
def get_quarantined_image(
    review_id: int,
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    review = db.get(PortfolioImageReview, review_id)
    if review is None:
        raise HTTPException(status_code=404, detail="Image review not found.")
    try:
        media_data = get_media_storage().read(review.storage_name, quarantine=True)
    except FileNotFoundError:
        raise HTTPException(status_code=404, detail="Quarantined image is unavailable.")
    except MediaStorageError:
        raise HTTPException(status_code=503, detail="Private media storage is temporarily unavailable.")
    return Response(
        content=media_data,
        media_type=review.mime_type,
        headers={"Cache-Control": "private, no-store", "X-Content-Type-Options": "nosniff"},
    )


@admin_router.patch("/{review_id}")
def decide_image_review(
    review_id: int,
    request: Request,
    payload: AdminImageReviewDecision,
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    review = db.get(PortfolioImageReview, review_id)
    if review is None:
        raise HTTPException(status_code=404, detail="Image review not found.")
    if review.status not in ("pending", "appeal_pending"):
        raise HTTPException(status_code=409, detail="This image review is already closed.")

    was_appeal = review.status == "appeal_pending"
    review.review_note = payload.review_note.strip() if payload.review_note else None
    review.reviewed_by = admin.id
    if was_appeal:
        review.appeal_status = payload.decision
        review.appeal_review_note = review.review_note
        review.appeal_reviewed_by = admin.id

    try:
        storage = get_media_storage()
    except MediaStorageError:
        raise HTTPException(status_code=503, detail="Persistent private media storage is not configured.")
    moved = False
    try:
        if payload.decision == "approved":
            if review.uploaded_media_id is None:
                try:
                    if not storage.exists(review.storage_name, quarantine=True):
                        raise HTTPException(status_code=404, detail="Quarantined image is unavailable.")
                    storage.promote(review.storage_name)
                    moved = True
                except MediaStorageError:
                    raise HTTPException(status_code=503, detail="Private media storage is temporarily unavailable.")
                media = UploadedMedia(
                    owner_user_id=review.owner_user_id,
                    storage_name=review.storage_name,
                    mime_type=review.mime_type,
                )
                db.add(media)
                # Flush is part of the same storage/database transaction boundary:
                # if it fails after promotion, restore the quarantined object.
                db.flush()
                review.uploaded_media_id = media.id
            review.status = "approved"
        else:
            review.status = "rejected"
        db.commit()
    except Exception:
        db.rollback()
        if moved:
            try:
                storage.restore(review.storage_name)
            except MediaStorageError:
                # Keep the original database transaction error; storage recovery is
                # observable through the provider and can be retried by operations.
                pass
        raise
    db.refresh(review)
    return _review_response(review, str(request.base_url))
