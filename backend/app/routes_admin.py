from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import func
from sqlalchemy.orm import Session

from .admin_security import get_admin_user
from .database import get_db
from .models import (
    AdminAccountAction,
    CastingApplication,
    CastingMessage,
    CastingMessageReport,
    CastingProject,
    CastingReview,
    CastingReviewReport,
    ArtistProfile,
    HirerProfile,
    PhotoVerification,
    PortfolioItem,
    User,
)

router = APIRouter(prefix="/api/v1/admin", tags=["admin control panel"])


class AdminOverviewResponse(BaseModel):
    total_users: int
    artists: int
    hirers: int
    active_users: int
    pending_message_reports: int
    pending_photo_verifications: int


class AdminMessageReportResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    message_id: int
    application_id: int
    project_title: str
    message_body: str
    sender_name: str
    reporter_name: str
    reason: str
    details: str | None
    status: str
    created_at: datetime


class AdminReportReview(BaseModel):
    decision: str = Field(pattern="^(reviewed|dismissed)$")


@router.get("/me")
def admin_identity(admin: User = Depends(get_admin_user)):
    return {"is_admin": True, "user_id": admin.id, "full_name": admin.full_name}


@router.get("/overview", response_model=AdminOverviewResponse)
def admin_overview(
    admin: User = Depends(get_admin_user), db: Session = Depends(get_db)
):
    return AdminOverviewResponse(
        total_users=db.query(func.count(User.id)).scalar() or 0,
        artists=db.query(func.count(User.id)).filter(User.role == "artist").scalar() or 0,
        hirers=db.query(func.count(User.id)).filter(User.role == "hirer").scalar() or 0,
        active_users=db.query(func.count(User.id)).filter(User.is_active.is_(True)).scalar() or 0,
        pending_message_reports=db.query(func.count(CastingMessageReport.id))
        .filter(CastingMessageReport.status == "pending").scalar() or 0,
        pending_photo_verifications=db.query(func.count(PhotoVerification.id))
        .filter(PhotoVerification.status == "pending").scalar() or 0,
    )


@router.get("/message-reports", response_model=list[AdminMessageReportResponse])
def list_message_reports(
    report_status: str = Query(default="pending", alias="status", pattern="^(pending|reviewed|dismissed|all)$"),
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    query = (
        db.query(
            CastingMessageReport,
            CastingMessage,
            CastingApplication,
            CastingProject,
            User.full_name.label("reporter_name"),
        )
        .join(CastingMessage, CastingMessageReport.message_id == CastingMessage.id)
        .join(CastingApplication, CastingMessage.application_id == CastingApplication.id)
        .join(CastingProject, CastingApplication.project_id == CastingProject.id)
        .join(User, CastingMessageReport.reporter_user_id == User.id)
    )
    if report_status != "all":
        query = query.filter(CastingMessageReport.status == report_status)

    rows = query.order_by(CastingMessageReport.created_at.asc()).offset(offset).limit(limit).all()
    results = []
    for report, message, application, project, reporter_name in rows:
        sender = db.get(User, message.sender_user_id)
        results.append(AdminMessageReportResponse(
            id=report.id,
            message_id=message.id,
            application_id=application.id,
            project_title=project.title,
            message_body=message.body,
            sender_name=sender.full_name if sender else "Unavailable account",
            reporter_name=reporter_name,
            reason=report.reason,
            details=report.details,
            status=report.status,
            created_at=report.created_at,
        ))
    return results


@router.get("/risk-signals")
def list_human_review_risk_signals(
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    """Surface repeated independent reports for human review; never enforce automatically."""
    report_count = func.count(CastingMessageReport.id)
    reporter_count = func.count(func.distinct(CastingMessageReport.reporter_user_id))
    message_count = func.count(func.distinct(CastingMessage.id))
    rows = (
        db.query(
            CastingMessage.sender_user_id,
            User.full_name,
            report_count.label("pending_report_count"),
            reporter_count.label("distinct_reporters"),
            message_count.label("distinct_messages"),
        )
        .join(CastingMessage, CastingMessageReport.message_id == CastingMessage.id)
        .join(User, CastingMessage.sender_user_id == User.id)
        .filter(CastingMessageReport.status == "pending")
        .group_by(CastingMessage.sender_user_id, User.full_name)
        .having(reporter_count >= 2, message_count >= 2)
        .order_by(report_count.desc(), CastingMessage.sender_user_id.asc())
        .offset(offset)
        .limit(limit)
        .all()
    )
    signals = []
    for user_id, full_name, pending_count, reporters, messages in rows:
        reason_rows = (
            db.query(CastingMessageReport.reason, func.count(CastingMessageReport.id))
            .join(CastingMessage, CastingMessageReport.message_id == CastingMessage.id)
            .filter(
                CastingMessage.sender_user_id == user_id,
                CastingMessageReport.status == "pending",
            )
            .group_by(CastingMessageReport.reason)
            .all()
        )
        signals.append({
            "user_id": user_id,
            "full_name": full_name,
            "signal": "multiple_independent_message_reports",
            "review_recommended": True,
            "pending_report_count": pending_count,
            "distinct_reporters": reporters,
            "distinct_messages": messages,
            "reason_counts": {reason: count for reason, count in reason_rows},
            "notice": (
                "Reports are unverified allegations, not proof of misconduct. "
                "Review the underlying conversations and evidence before taking any action."
            ),
        })
    return signals


@router.patch("/message-reports/{report_id}", response_model=AdminMessageReportResponse)
def review_message_report(
    report_id: int,
    payload: AdminReportReview,
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    report = db.get(CastingMessageReport, report_id)
    if report is None:
        raise HTTPException(status_code=404, detail="Message report not found.")
    if report.status != "pending":
        raise HTTPException(status_code=409, detail="Only pending reports can be reviewed.")

    report.status = payload.decision
    db.commit()
    db.refresh(report)
    message = db.get(CastingMessage, report.message_id)
    application = db.get(CastingApplication, message.application_id)
    project = db.get(CastingProject, application.project_id)
    sender = db.get(User, message.sender_user_id)
    reporter = db.get(User, report.reporter_user_id)
    return AdminMessageReportResponse(
        id=report.id,
        message_id=message.id,
        application_id=application.id,
        project_title=project.title,
        message_body=message.body,
        sender_name=sender.full_name if sender else "Unavailable account",
        reporter_name=reporter.full_name if reporter else "Unavailable account",
        reason=report.reason,
        details=report.details,
        status=report.status,
        created_at=report.created_at,
    )


class AdminUserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    full_name: str
    role: str
    is_active: bool


class AdminAccountStatusUpdate(BaseModel):
    is_active: bool
    reason: str = Field(min_length=3, max_length=500)


class AdminAccountActionResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    admin_user_id: int
    target_user_id: int
    action: str
    reason: str
    created_at: datetime


@router.get("/users", response_model=list[AdminUserResponse])
def list_managed_users(
    role: str = Query(default="all", pattern="^(all|artist|hirer)$"),
    search: str | None = Query(default=None, max_length=120),
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    query = db.query(User).filter(User.role.in_(["artist", "hirer"]))
    if role != "all":
        query = query.filter(User.role == role)
    if search and search.strip():
        term = "%" + search.strip().replace("%", "\\%").replace("_", "\\_") + "%"
        query = query.filter(User.full_name.ilike(term))
    return query.order_by(User.id.desc()).offset(offset).limit(limit).all()


@router.patch("/users/{user_id}/status", response_model=AdminUserResponse)
def update_managed_user_status(
    user_id: int,
    payload: AdminAccountStatusUpdate,
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    target = db.get(User, user_id)
    if target is None or target.role not in ("artist", "hirer"):
        raise HTTPException(status_code=404, detail="Artist or hirer account not found.")
    if target.id == admin.id:
        raise HTTPException(status_code=409, detail="Admin account cannot be changed here.")
    if target.is_active == payload.is_active:
        raise HTTPException(status_code=409, detail="Account already has the requested status.")

    target.is_active = payload.is_active
    db.add(AdminAccountAction(
        admin_user_id=admin.id,
        target_user_id=target.id,
        action="reactivated" if payload.is_active else "suspended",
        reason=payload.reason.strip(),
    ))
    db.commit()
    db.refresh(target)
    return target


@router.get("/account-actions", response_model=list[AdminAccountActionResponse])
def list_account_actions(
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    return (
        db.query(AdminAccountAction)
        .order_by(AdminAccountAction.created_at.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )


@router.get("/users/{user_id}/details")
def get_managed_user_details(
    user_id: int,
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    target = db.get(User, user_id)
    if target is None or target.role not in ("artist", "hirer"):
        raise HTTPException(status_code=404, detail="Artist or hirer account not found.")

    result = {
        "id": target.id,
        "full_name": target.full_name,
        "role": target.role,
        "is_active": target.is_active,
        "profile": {},
        "portfolio": [],
        "photo_verification": None,
    }

    if target.role == "artist":
        profile = db.query(ArtistProfile).filter_by(user_id=target.id).first()
        if profile:
            result["profile"] = {
                "category": profile.category,
                "city": profile.city,
            }
        items = (
            db.query(PortfolioItem)
            .filter_by(artist_user_id=target.id)
            .order_by(PortfolioItem.id.desc())
            .all()
        )
        result["portfolio"] = [
            {
                "id": item.id,
                "title": item.title,
                "media_type": item.media_type,
                "media_url": item.media_url,
                "description": item.description,
                "is_public": item.is_public,
            }
            for item in items
        ]
        verification = db.query(PhotoVerification).filter_by(user_id=target.id).first()
        if verification:
            result["photo_verification"] = {
                "status": verification.status,
                "review_note": verification.review_note,
                "reviewed_by": verification.reviewed_by,
            }
    else:
        profile = db.query(HirerProfile).filter_by(user_id=target.id).first()
        if profile:
            result["profile"] = {
                "organization_name": profile.organization_name,
                "organization_type": profile.organization_type,
            }

    return result


class AdminCastingReviewReportResponse(BaseModel):
    id: int
    review_id: int
    rating: int
    comment: str | None
    review_status: str
    reporter_user_id: int
    reason: str
    details: str | None
    status: str
    created_at: datetime


class AdminCastingReviewReportDecision(BaseModel):
    decision: str = Field(pattern="^(hide|dismiss)$")
    admin_note: str | None = Field(default=None, max_length=500)


@router.get("/casting-review-reports", response_model=list[AdminCastingReviewReportResponse])
def list_casting_review_reports(
    report_status: str = Query(default="pending", alias="status", pattern="^(pending|resolved|dismissed|all)$"),
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    query = db.query(CastingReviewReport, CastingReview).join(
        CastingReview, CastingReviewReport.review_id == CastingReview.id
    )
    if report_status != "all":
        query = query.filter(CastingReviewReport.status == report_status)
    rows = query.order_by(
        CastingReviewReport.created_at.desc(), CastingReviewReport.id.desc()
    ).offset(offset).limit(limit).all()
    return [
        AdminCastingReviewReportResponse(
            id=report.id,
            review_id=review.id,
            rating=review.rating,
            comment=review.comment,
            review_status=review.moderation_status,
            reporter_user_id=report.reporter_user_id,
            reason=report.reason,
            details=report.details,
            status=report.status,
            created_at=report.created_at,
        )
        for report, review in rows
    ]


@router.patch(
    "/casting-review-reports/{report_id}",
    response_model=AdminCastingReviewReportResponse,
)
def decide_casting_review_report(
    report_id: int,
    payload: AdminCastingReviewReportDecision,
    admin: User = Depends(get_admin_user),
    db: Session = Depends(get_db),
):
    report = db.get(CastingReviewReport, report_id)
    if report is None:
        raise HTTPException(status_code=404, detail="Casting review report not found.")
    if report.status != "pending":
        raise HTTPException(status_code=409, detail="Only pending review reports can be decided.")
    review = db.get(CastingReview, report.review_id)
    if review is None:
        raise HTTPException(status_code=404, detail="Reported casting review not found.")

    report.admin_user_id = admin.id
    report.admin_decision = payload.decision
    report.admin_note = payload.admin_note.strip() if payload.admin_note and payload.admin_note.strip() else None
    report.reviewed_at = datetime.now(timezone.utc)
    if payload.decision == "hide":
        review.moderation_status = "hidden"
        report.status = "resolved"
    else:
        report.status = "dismissed"

    db.commit()
    db.refresh(report)
    return AdminCastingReviewReportResponse(
        id=report.id,
        review_id=review.id,
        rating=review.rating,
        comment=review.comment,
        review_status=review.moderation_status,
        reporter_user_id=report.reporter_user_id,
        reason=report.reason,
        details=report.details,
        status=report.status,
        created_at=report.created_at,
    )
