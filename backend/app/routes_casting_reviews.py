from datetime import datetime, timezone

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Query, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import func
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import CastingApplication, CastingCompletion, CastingProject, CastingReview, CastingReviewReport, Notification, User
from .push_delivery import dispatch_notification

router = APIRouter(prefix="/api/v1", tags=["casting completion and ratings"])


class CompletionResponse(BaseModel):
    application_id: int
    hirer_confirmed: bool
    artist_confirmed: bool
    completed: bool
    completed_at: datetime | None
    reviewed_by_current_user: bool = False


class CastingReviewCreate(BaseModel):
    rating: int = Field(ge=1, le=5)
    comment: str | None = Field(default=None, max_length=1000)


class CastingReviewResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    application_id: int
    reviewer_user_id: int
    reviewee_user_id: int
    rating: int
    comment: str | None
    created_at: datetime


class PublicCastingReviewResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    rating: int
    comment: str | None
    created_at: datetime


class CastingReviewReportCreate(BaseModel):
    reason: str = Field(pattern="^(harassment|hate_speech|spam|privacy|false_information|other)$")
    details: str | None = Field(default=None, max_length=500)


class CastingReviewReportResponse(BaseModel):
    id: int
    review_id: int
    status: str


class RatingSummaryResponse(BaseModel):
    user_id: int
    average_rating: float | None
    review_count: int
    reviews: list[PublicCastingReviewResponse]


def _get_participation(application_id: int, user: User, db: Session):
    row = (
        db.query(CastingApplication, CastingProject)
        .join(CastingProject, CastingApplication.project_id == CastingProject.id)
        .filter(CastingApplication.id == application_id)
        .first()
    )
    if row is None:
        raise HTTPException(status_code=404, detail="Casting application not found.")
    application, project = row
    if user.id not in {project.hirer_user_id, application.artist_user_id}:
        raise HTTPException(status_code=403, detail="Only the casting participants can access this engagement.")
    return application, project


@router.post(
    "/casting-applications/{application_id}/completion/confirm",
    response_model=CompletionResponse,
)
def confirm_casting_completion(
    application_id: int,
    background_tasks: BackgroundTasks,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    application, project = _get_participation(application_id, user, db)
    # Serialize both participants' first confirmations on the parent application row.
    # Locking only an existing completion row cannot protect the first insert race.
    application = db.query(CastingApplication).filter_by(id=application.id).with_for_update().one()
    if application.status != "selected":
        raise HTTPException(status_code=409, detail="Only a selected casting engagement can be marked complete.")

    completion = db.query(CastingCompletion).filter_by(application_id=application.id).with_for_update().first()
    if completion is None:
        completion = CastingCompletion(application_id=application.id)
        db.add(completion)
        db.flush()

    now = datetime.now(timezone.utc)
    newly_confirmed = False
    created_notifications: list[Notification] = []
    if user.id == project.hirer_user_id:
        if completion.hirer_confirmed_at is None:
            completion.hirer_confirmed_at = now
            newly_confirmed = True
        recipient_user_id = application.artist_user_id
        actor_label = "Hirer"
    else:
        if completion.artist_confirmed_at is None:
            completion.artist_confirmed_at = now
            newly_confirmed = True
        recipient_user_id = project.hirer_user_id
        actor_label = "Artist"

    if newly_confirmed:
        notification = Notification(
            user_id=recipient_user_id,
            title="Casting completion confirmation",
            body=f"{actor_label} ne casting engagement complete hone ki confirmation di hai. Apni confirmation review karein.",
            kind="casting_completion_confirmation",
            related_type="casting_application",
            related_id=application.id,
        )
        db.add(notification)
        created_notifications.append(notification)

    if completion.hirer_confirmed_at is not None and completion.artist_confirmed_at is not None:
        if completion.completed_at is None:
            completion.completed_at = now
            for participant_id, title in (
                (project.hirer_user_id, "Casting engagement completed"),
                (application.artist_user_id, "Casting engagement completed"),
            ):
                notification = Notification(
                    user_id=participant_id,
                    title=title,
                    body="Dono participants ne completion confirm kar diya hai. Ab aap ek doosre ko rating aur review de sakte hain.",
                    kind="casting_completed",
                    related_type="casting_application",
                    related_id=application.id,
                )
                db.add(notification)
                created_notifications.append(notification)

    db.commit()
    db.refresh(completion)
    for notification in created_notifications:
        db.refresh(notification)
        background_tasks.add_task(dispatch_notification, notification.id)
    return CompletionResponse(
        application_id=application.id,
        hirer_confirmed=completion.hirer_confirmed_at is not None,
        artist_confirmed=completion.artist_confirmed_at is not None,
        completed=completion.completed_at is not None,
        completed_at=completion.completed_at,
        reviewed_by_current_user=db.query(CastingReview.id).filter_by(
            application_id=application.id, reviewer_user_id=user.id
        ).first() is not None,
    )


@router.get("/casting-applications/{application_id}/completion", response_model=CompletionResponse)
def get_casting_completion(
    application_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    application, _ = _get_participation(application_id, user, db)
    completion = db.query(CastingCompletion).filter_by(application_id=application.id).first()
    return CompletionResponse(
        application_id=application.id,
        hirer_confirmed=bool(completion and completion.hirer_confirmed_at),
        artist_confirmed=bool(completion and completion.artist_confirmed_at),
        completed=bool(completion and completion.completed_at),
        completed_at=completion.completed_at if completion else None,
        reviewed_by_current_user=db.query(CastingReview.id).filter_by(
            application_id=application.id, reviewer_user_id=user.id
        ).first() is not None,
    )


@router.post(
    "/casting-applications/{application_id}/reviews",
    response_model=CastingReviewResponse,
    status_code=status.HTTP_201_CREATED,
)
def create_casting_review(
    application_id: int,
    payload: CastingReviewCreate,
    background_tasks: BackgroundTasks,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    application, project = _get_participation(application_id, user, db)
    completion = db.query(CastingCompletion).filter_by(application_id=application.id).first()
    if completion is None or completion.completed_at is None:
        raise HTTPException(status_code=409, detail="Reviews are available only after both participants confirm completion.")

    reviewee_user_id = application.artist_user_id if user.id == project.hirer_user_id else project.hirer_user_id
    existing = db.query(CastingReview).filter_by(
        application_id=application.id, reviewer_user_id=user.id
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="You have already reviewed this casting engagement.")

    review = CastingReview(
        application_id=application.id,
        reviewer_user_id=user.id,
        reviewee_user_id=reviewee_user_id,
        rating=payload.rating,
        comment=payload.comment.strip() if payload.comment and payload.comment.strip() else None,
    )
    db.add(review)
    notification = Notification(
        user_id=reviewee_user_id,
        title="New casting review received",
        body="Aapke completed casting engagement par naya rating aur review mila hai.",
        kind="casting_review_received",
        related_type="casting_application",
        related_id=application.id,
    )
    db.add(notification)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="You have already reviewed this casting engagement.")
    db.refresh(review)
    db.refresh(notification)
    background_tasks.add_task(dispatch_notification, notification.id)
    return review


@router.post(
    "/casting-reviews/{review_id}/reports",
    response_model=CastingReviewReportResponse,
    status_code=status.HTTP_201_CREATED,
)
def report_casting_review(
    review_id: int,
    payload: CastingReviewReportCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    review = db.get(CastingReview, review_id)
    if review is None or review.moderation_status != "visible":
        raise HTTPException(status_code=404, detail="Review not found.")
    if review.reviewer_user_id == user.id:
        raise HTTPException(status_code=403, detail="Review authors cannot report their own review.")
    existing = db.query(CastingReviewReport).filter_by(
        review_id=review.id, reporter_user_id=user.id
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="You have already reported this review.")
    report = CastingReviewReport(
        review_id=review.id,
        reporter_user_id=user.id,
        reason=payload.reason,
        details=payload.details.strip() if payload.details and payload.details.strip() else None,
    )
    db.add(report)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="You have already reported this review.")
    db.refresh(report)
    return CastingReviewReportResponse(id=report.id, review_id=review.id, status=report.status)


@router.get("/users/{user_id}/ratings", response_model=RatingSummaryResponse)
def get_user_rating_summary(
    user_id: int,
    offset: int = Query(default=0, ge=0),
    limit: int = Query(default=20, ge=1, le=100),
    db: Session = Depends(get_db),
):
    if db.get(User, user_id) is None:
        raise HTTPException(status_code=404, detail="User not found.")
    average, count = db.query(
        func.avg(CastingReview.rating), func.count(CastingReview.id)
    ).filter(CastingReview.reviewee_user_id == user_id, CastingReview.moderation_status == "visible").one()
    reviews = (
        db.query(CastingReview)
        .filter(CastingReview.reviewee_user_id == user_id, CastingReview.moderation_status == "visible")
        .order_by(CastingReview.created_at.desc(), CastingReview.id.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )
    return RatingSummaryResponse(
        user_id=user_id,
        average_rating=round(float(average), 2) if average is not None else None,
        review_count=int(count or 0),
        reviews=reviews,
    )
