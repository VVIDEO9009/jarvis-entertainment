import re
import unicodedata
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import func
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import CastingApplication, CastingMessage, CastingMessageReport, CastingProject, CastingUserBlock, User
from .notification_service import create_notification

router = APIRouter(prefix="/api/v1/casting-applications", tags=["controlled casting communication"])

# This is a first-layer text filter, not a guarantee against every possible workaround.
_CONTACT_PATTERNS = [
    re.compile(r"(?i)\b[\w.+-]+@[\w.-]+\.[a-z]{2,}\b"),
    re.compile(r"(?i)\b(?:https?://|www\.)\S+"),
    re.compile(r"(?i)\b(?:wa\.me|t\.me|telegram|whatsapp|instagram|insta|facebook|snapchat)\b"),
    re.compile(r"(?i)(?:\+?\d[\s().-]*){8,}"),
    re.compile(r"(?i)\B@[a-z0-9_.]{3,}"),
    re.compile(r"(?i)\b(?:call|text|message)\s+me\b"),
]


def contains_contact_details(value: str) -> bool:
    normalized = unicodedata.normalize("NFKC", value)
    # Strip all Unicode format controls (including zero-width joiners and
    # directional controls), not just a short list of zero-width characters.
    normalized = "".join(
        character for character in normalized
        if unicodedata.category(character) != "Cf"
    )
    return any(pattern.search(normalized) for pattern in _CONTACT_PATTERNS)


class CastingMessageCreate(BaseModel):
    body: str = Field(min_length=1, max_length=2000)


class CastingMessageResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    application_id: int
    sender_user_id: int
    body: str
    created_at: datetime


MESSAGE_RATE_LIMIT_COUNT = 15
MESSAGE_RATE_LIMIT_WINDOW_SECONDS = 60


def enforce_message_rate_limit(user: User, db: Session) -> None:
    """Limit accepted messages per user using a database transaction lock.

    PostgreSQL's row-level lock serializes concurrent sends by the same user
    across API workers. SQLite ignores SELECT FOR UPDATE and is intended only
    for local development and tests, not concurrent production traffic.
    """
    db.query(User.id).filter(User.id == user.id).with_for_update().one()

    now = datetime.now(timezone.utc)
    window_start = now - timedelta(seconds=MESSAGE_RATE_LIMIT_WINDOW_SECONDS)
    recent_messages = db.query(func.count(CastingMessage.id)).filter(
        CastingMessage.sender_user_id == user.id,
        CastingMessage.created_at >= window_start,
    ).scalar() or 0

    if recent_messages < MESSAGE_RATE_LIMIT_COUNT:
        return

    oldest_message = db.query(func.min(CastingMessage.created_at)).filter(
        CastingMessage.sender_user_id == user.id,
        CastingMessage.created_at >= window_start,
    ).scalar()
    retry_after = MESSAGE_RATE_LIMIT_WINDOW_SECONDS
    if oldest_message is not None:
        if oldest_message.tzinfo is None:
            oldest_message = oldest_message.replace(tzinfo=timezone.utc)
        retry_after = max(
            1,
            int((oldest_message + timedelta(seconds=MESSAGE_RATE_LIMIT_WINDOW_SECONDS) - now).total_seconds()) + 1,
        )

    db.rollback()
    raise HTTPException(
        status_code=status.HTTP_429_TOO_MANY_REQUESTS,
        detail="You are sending messages too quickly. Please wait before sending another message.",
        headers={"Retry-After": str(retry_after)},
    )


def get_participating_application(application_id: int, user: User, db: Session):
    row = (
        db.query(CastingApplication, CastingProject)
        .join(CastingProject, CastingApplication.project_id == CastingProject.id)
        .filter(CastingApplication.id == application_id)
        .first()
    )
    if row is None:
        raise HTTPException(status_code=404, detail="Casting application not found.")
    application, project = row
    is_artist = user.role == "artist" and application.artist_user_id == user.id
    is_hirer = user.role == "hirer" and project.hirer_user_id == user.id
    if not (is_artist or is_hirer):
        raise HTTPException(status_code=403, detail="Only the artist applicant and project hirer can access this conversation.")
    return application


@router.get("/{application_id}/messages", response_model=list[CastingMessageResponse])
def list_casting_messages(
    application_id: int,
    after_id: int = Query(default=0, ge=0),
    limit: int = Query(default=50, ge=1, le=100),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    application = get_participating_application(application_id, user, db)
    return (
        db.query(CastingMessage)
        .filter(
            CastingMessage.application_id == application.id,
            CastingMessage.id > after_id,
        )
        .order_by(CastingMessage.id.asc())
        .limit(limit)
        .all()
    )


@router.post("/{application_id}/messages", response_model=CastingMessageResponse,
             status_code=status.HTTP_201_CREATED)
def send_casting_message(
    application_id: int,
    payload: CastingMessageCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    application = get_participating_application(application_id, user, db)
    project = db.get(CastingProject, application.project_id)
    recipient_user_id = (
        project.hirer_user_id if user.id == application.artist_user_id
        else application.artist_user_id
    )
    if db.query(CastingUserBlock).filter(
        CastingUserBlock.application_id == application.id,
        (
            (CastingUserBlock.blocker_user_id == user.id)
            | (CastingUserBlock.blocked_user_id == user.id)
        ),
    ).first() is not None:
        raise HTTPException(status_code=403, detail="Messaging is unavailable because a participant has blocked this conversation.")
    body = payload.body.strip()
    if not body:
        raise HTTPException(status_code=422, detail="Message cannot be empty.")
    if contains_contact_details(body):
        raise HTTPException(
            status_code=422,
            detail="For everyone's safety, phone numbers, email addresses, links and social/contact handles cannot be shared. Keep communication inside JARVIS ENTERTAINMENT.",
        )
    enforce_message_rate_limit(user, db)
    message = CastingMessage(
        application_id=application.id,
        sender_user_id=user.id,
        body=body,
    )
    db.add(message)
    create_notification(
        db,
        user_id=recipient_user_id,
        title="New casting message",
        body=f"{user.full_name} sent you a message.",
        kind="message",
        related_type="casting_application",
        related_id=application.id,
    )
    db.commit()
    db.refresh(message)
    return message


class CastingMessageReportCreate(BaseModel):
    reason: str = Field(min_length=3, max_length=40)
    details: str | None = Field(default=None, max_length=1000)


class CastingMessageReportResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    message_id: int
    reason: str
    details: str | None
    status: str
    created_at: datetime


@router.post("/{application_id}/messages/{message_id}/report",
             response_model=CastingMessageReportResponse,
             status_code=status.HTTP_201_CREATED)
def report_casting_message(
    application_id: int,
    message_id: int,
    payload: CastingMessageReportCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    application = get_participating_application(application_id, user, db)
    message = (
        db.query(CastingMessage)
        .filter(
            CastingMessage.id == message_id,
            CastingMessage.application_id == application.id,
        )
        .first()
    )
    if message is None:
        raise HTTPException(status_code=404, detail="Message not found in this conversation.")
    if message.sender_user_id == user.id:
        raise HTTPException(status_code=422, detail="You cannot report your own message.")
    existing = (
        db.query(CastingMessageReport)
        .filter(
            CastingMessageReport.message_id == message.id,
            CastingMessageReport.reporter_user_id == user.id,
        )
        .first()
    )
    if existing is not None:
        raise HTTPException(status_code=409, detail="You have already reported this message.")
    reason = payload.reason.strip().lower()
    allowed_reasons = {"harassment", "scam", "contact_sharing", "inappropriate", "other"}
    if reason not in allowed_reasons:
        raise HTTPException(status_code=422, detail="Choose a valid report reason.")
    details = payload.details.strip() if payload.details else None
    report = CastingMessageReport(
        message_id=message.id,
        reporter_user_id=user.id,
        reason=reason,
        details=details or None,
    )
    db.add(report)
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(status_code=409, detail="You have already reported this message.") from exc
    db.refresh(report)
    return report


def get_conversation_other_participant(application_id: int, user: User, db: Session):
    application = get_participating_application(application_id, user, db)
    project = db.get(CastingProject, application.project_id)
    other_user_id = (
        project.hirer_user_id if user.id == application.artist_user_id
        else application.artist_user_id
    )
    return application, other_user_id


@router.get("/{application_id}/block-status")
def get_casting_block_status(
    application_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    application, other_user_id = get_conversation_other_participant(application_id, user, db)
    blocked_by_me = db.query(CastingUserBlock).filter_by(
        application_id=application.id,
        blocker_user_id=user.id,
        blocked_user_id=other_user_id,
    ).first() is not None
    blocked_by_other = db.query(CastingUserBlock).filter_by(
        application_id=application.id,
        blocker_user_id=other_user_id,
        blocked_user_id=user.id,
    ).first() is not None
    return {
        "application_id": application.id,
        "blocked_by_me": blocked_by_me,
        "blocked_by_other": blocked_by_other,
        "can_send_messages": not (blocked_by_me or blocked_by_other),
    }


@router.post("/{application_id}/block", status_code=status.HTTP_201_CREATED)
def block_casting_participant(
    application_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    application, other_user_id = get_conversation_other_participant(application_id, user, db)
    existing = db.query(CastingUserBlock).filter_by(
        application_id=application.id,
        blocker_user_id=user.id,
        blocked_user_id=other_user_id,
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="This participant is already blocked.")
    db.add(CastingUserBlock(
        application_id=application.id,
        blocker_user_id=user.id,
        blocked_user_id=other_user_id,
    ))
    db.commit()
    return {"blocked": True, "application_id": application.id}


@router.delete("/{application_id}/block")
def unblock_casting_participant(
    application_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    application, other_user_id = get_conversation_other_participant(application_id, user, db)
    existing = db.query(CastingUserBlock).filter_by(
        application_id=application.id,
        blocker_user_id=user.id,
        blocked_user_id=other_user_id,
    ).first()
    if existing is None:
        raise HTTPException(status_code=404, detail="You have not blocked this participant.")
    db.delete(existing)
    db.commit()
    return {"blocked": False, "application_id": application.id}
