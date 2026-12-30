from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import AuditionInvitation, CastingApplication, CastingProject, CastingProjectReport, HirerVerification, User
from .routes_messages import contains_contact_details
from .notification_service import create_notification

router = APIRouter(prefix="/api/v1/casting-projects", tags=["casting projects"])


class CastingProjectCreate(BaseModel):
    title: str = Field(min_length=3, max_length=160)
    category: str = Field(min_length=2, max_length=80)
    description: str = Field(min_length=20, max_length=5000)
    city: str = Field(min_length=2, max_length=100)
    compensation: str | None = Field(default=None, max_length=160)
    audition_details: str | None = Field(default=None, max_length=1000)
    deadline: datetime | None = None


class CastingProjectUpdate(CastingProjectCreate):
    status: str = Field(default="open", pattern="^(open|closed)$")


class CastingProjectResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    category: str
    description: str
    city: str
    compensation: str | None
    audition_details: str | None
    deadline: datetime | None
    status: str
    hirer_verified: bool = False
    created_at: datetime


def detect_project_risk_flags(*values: str | None) -> list[str]:
    """Return review hints only; these never automatically reject or suspend a project."""
    text = " ".join(value or "" for value in values).casefold()
    checks = {
        "upfront_fee_request": (
            "registration fee", "application fee", "security deposit",
            "processing fee", "pay to apply", "payment to apply", "advance payment",
        ),
        "guaranteed_selection_claim": (
            "guaranteed selection", "guaranteed role", "100% selection",
            "confirmed role after payment",
        ),
    }
    return [flag for flag, phrases in checks.items() if any(phrase in text for phrase in phrases)]


def require_hirer(user: User) -> None:
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")


def validate_deadline(deadline: datetime | None) -> None:
    if deadline is not None:
        if deadline.tzinfo is None:
            raise HTTPException(status_code=422, detail="Deadline must include a timezone.")
        if deadline <= datetime.now(timezone.utc):
            raise HTTPException(status_code=422, detail="Deadline must be in the future.")


@router.post("", response_model=CastingProjectResponse, status_code=status.HTTP_201_CREATED)
def create_casting_project(
    payload: CastingProjectCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_hirer(user)
    validate_deadline(payload.deadline)
    if contains_contact_details(payload.description) or contains_contact_details(payload.audition_details or ""):
        raise HTTPException(status_code=422, detail="Contact details and external links cannot be placed in casting details. Keep communication inside JARVIS ENTERTAINMENT.")
    project = CastingProject(
        hirer_user_id=user.id,
        title=payload.title.strip(),
        category=payload.category.strip(),
        description=payload.description.strip(),
        city=payload.city.strip(),
        compensation=payload.compensation.strip() if payload.compensation else None,
        audition_details=payload.audition_details.strip() if payload.audition_details else None,
        deadline=payload.deadline,
        safety_risk_flags=",".join(detect_project_risk_flags(payload.title, payload.description, payload.compensation, payload.audition_details)) or None,
    )
    db.add(project)
    db.commit()
    db.refresh(project)
    return project


@router.get("/mine", response_model=list[CastingProjectResponse])
def list_my_casting_projects(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_hirer(user)
    return (
        db.query(CastingProject)
        .filter(CastingProject.hirer_user_id == user.id)
        .order_by(CastingProject.id.desc())
        .all()
    )


@router.get("/open", response_model=list[CastingProjectResponse])
def browse_open_casting_projects(
    q: str | None = Query(default=None, max_length=100),
    category: str | None = Query(default=None, max_length=80),
    city: str | None = Query(default=None, max_length=100),
    offset: int = Query(default=0, ge=0),
    limit: int = Query(default=30, ge=1, le=100),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    query = (
        db.query(CastingProject, HirerVerification.status)
        .join(User, CastingProject.hirer_user_id == User.id)
        .outerjoin(HirerVerification, HirerVerification.user_id == CastingProject.hirer_user_id)
        .filter(CastingProject.status == "open", User.is_active.is_(True))
    )
    if q and q.strip():
        query = query.filter(CastingProject.title.ilike("%" + q.strip() + "%"))
    if category and category.strip():
        query = query.filter(CastingProject.category.ilike("%" + category.strip() + "%"))
    if city and city.strip():
        query = query.filter(CastingProject.city.ilike("%" + city.strip() + "%"))
    rows = query.order_by(CastingProject.id.desc()).offset(offset).limit(limit).all()
    return [
        {
            "id": project.id,
            "title": project.title,
            "category": project.category,
            "description": project.description,
            "city": project.city,
            "compensation": project.compensation,
            "audition_details": project.audition_details,
            "deadline": project.deadline,
            "status": project.status,
            "hirer_verified": verification_status == "approved",
            "created_at": project.created_at,
        }
        for project, verification_status in rows
    ]


@router.put("/{project_id}", response_model=CastingProjectResponse)
def update_casting_project(
    project_id: int,
    payload: CastingProjectUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_hirer(user)
    validate_deadline(payload.deadline)
    if contains_contact_details(payload.description) or contains_contact_details(payload.audition_details or ""):
        raise HTTPException(status_code=422, detail="Contact details and external links cannot be placed in casting details. Keep communication inside JARVIS ENTERTAINMENT.")
    project = db.query(CastingProject).filter_by(id=project_id, hirer_user_id=user.id).first()
    if project is None:
        raise HTTPException(status_code=404, detail="Casting project not found.")
    project.title = payload.title.strip()
    project.category = payload.category.strip()
    project.description = payload.description.strip()
    project.city = payload.city.strip()
    project.compensation = payload.compensation.strip() if payload.compensation else None
    project.audition_details = payload.audition_details.strip() if payload.audition_details else None
    project.deadline = payload.deadline
    project.status = payload.status
    project.safety_risk_flags = ",".join(detect_project_risk_flags(payload.title, payload.description, payload.compensation, payload.audition_details)) or None
    db.commit()
    db.refresh(project)
    return project


@router.patch("/{project_id}/close", response_model=CastingProjectResponse)
def close_casting_project(
    project_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_hirer(user)
    project = db.query(CastingProject).filter_by(id=project_id, hirer_user_id=user.id).first()
    if project is None:
        raise HTTPException(status_code=404, detail="Casting project not found.")
    project.status = "closed"
    db.commit()
    db.refresh(project)
    return project


class CastingApplicationCreate(BaseModel):
    message: str = Field(min_length=10, max_length=2000)


class AuditionInvitationResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    scheduled_at: datetime
    mode: str
    location: str | None = None
    meeting_url: str | None = None
    instructions: str | None = None
    status: str
    updated_at: datetime


class AuditionInvitationUpsert(BaseModel):
    scheduled_at: datetime
    mode: str = Field(pattern="^(online|offline)$")
    location: str | None = Field(default=None, max_length=500)
    meeting_url: str | None = Field(default=None, max_length=1000)
    instructions: str | None = Field(default=None, max_length=1500)


class CastingApplicationResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    project_id: int
    artist_user_id: int
    message: str
    status: str
    created_at: datetime
    audition: AuditionInvitationResponse | None = None


class HirerApplicationResponse(CastingApplicationResponse):
    artist_name: str


class ArtistApplicationResponse(CastingApplicationResponse):
    project_title: str
    project_category: str
    project_city: str


class CastingApplicationStatusUpdate(BaseModel):
    status: str = Field(pattern="^(shortlisted|rejected|selected)$")


@router.post("/{project_id}/applications", response_model=CastingApplicationResponse,
             status_code=status.HTTP_201_CREATED)
def apply_to_casting_project(
    project_id: int,
    payload: CastingApplicationCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    if contains_contact_details(payload.message):
        raise HTTPException(status_code=422, detail="Contact details and external links cannot be shared in applications. Keep communication inside JARVIS ENTERTAINMENT.")
    project = db.query(CastingProject).filter(
        CastingProject.id == project_id,
        CastingProject.status == "open",
    ).first()
    if project is None:
        raise HTTPException(status_code=404, detail="Open casting project not found.")
    if project.deadline is not None:
        deadline = project.deadline
        if deadline.tzinfo is None:
            deadline = deadline.replace(tzinfo=timezone.utc)
        if deadline <= datetime.now(timezone.utc):
            raise HTTPException(status_code=409, detail="Application deadline has passed.")
    existing = db.query(CastingApplication).filter_by(
        project_id=project_id, artist_user_id=user.id
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="You have already applied to this project.")
    application = CastingApplication(
        project_id=project_id, artist_user_id=user.id, message=payload.message.strip()
    )
    db.add(application)
    create_notification(
        db,
        user_id=project.hirer_user_id,
        title="New casting application",
        body=f"{user.full_name} applied to {project.title}.",
        kind="application",
        related_type="casting_project",
        related_id=project.id,
    )
    db.commit()
    db.refresh(application)
    return application


@router.patch("/{project_id}/applications/withdraw", response_model=CastingApplicationResponse)
def withdraw_my_application(
    project_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    application = db.query(CastingApplication).filter_by(
        project_id=project_id, artist_user_id=user.id
    ).first()
    if application is None:
        raise HTTPException(status_code=404, detail="Your application was not found.")
    if application.status not in {"submitted", "shortlisted"}:
        raise HTTPException(
            status_code=409,
            detail="Only submitted or shortlisted applications can be withdrawn.",
        )
    application.status = "withdrawn"
    project = db.get(CastingProject, application.project_id)
    if project is not None:
        create_notification(
            db,
            user_id=project.hirer_user_id,
            title="Casting application withdrawn",
            body=f"{user.full_name} withdrew their application for {project.title}.",
            kind="application_status",
            related_type="casting_application",
            related_id=application.id,
        )
    db.commit()
    db.refresh(application)
    return application


@router.get("/my-applications", response_model=list[ArtistApplicationResponse])
def list_my_applications(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    rows = (
        db.query(CastingApplication, CastingProject)
        .join(CastingProject, CastingApplication.project_id == CastingProject.id)
        .filter(CastingApplication.artist_user_id == user.id)
        .order_by(CastingApplication.id.desc())
        .limit(100)
        .all()
    )
    return [
        ArtistApplicationResponse(
            id=application.id,
            project_id=application.project_id,
            artist_user_id=application.artist_user_id,
            message=application.message,
            status=application.status,
            created_at=application.created_at,
            project_title=project.title,
            project_category=project.category,
            project_city=project.city,
            audition=_audition_response(db, application.id),
        )
        for application, project in rows
    ]


@router.patch("/{project_id}/applications/{application_id}", response_model=CastingApplicationResponse)
def update_application_status(
    project_id: int,
    application_id: int,
    payload: CastingApplicationStatusUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_hirer(user)
    project = db.query(CastingProject).filter_by(
        id=project_id, hirer_user_id=user.id
    ).first()
    if project is None:
        raise HTTPException(status_code=404, detail="Casting project not found.")
    application = db.query(CastingApplication).filter_by(
        id=application_id, project_id=project_id
    ).first()
    if application is None:
        raise HTTPException(status_code=404, detail="Application not found.")
    current_status = application.status
    allowed_transitions = {
        "submitted": {"shortlisted", "rejected", "selected"},
        "shortlisted": {"rejected", "selected"},
    }
    if payload.status == current_status:
        return application
    if payload.status not in allowed_transitions.get(current_status, set()):
        raise HTTPException(
            status_code=409,
            detail=f"Application status cannot change from {current_status} to {payload.status}.",
        )
    application.status = payload.status
    create_notification(
        db,
        user_id=application.artist_user_id,
        title="Casting application update",
        body=f"Your application for {project.title} was {payload.status}.",
        kind="application_status",
        related_type="casting_application",
        related_id=application.id,
    )
    db.commit()
    db.refresh(application)
    return application


@router.get("/{project_id}/applications", response_model=list[HirerApplicationResponse])
def list_project_applications(
    project_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_hirer(user)
    project = db.query(CastingProject).filter_by(
        id=project_id, hirer_user_id=user.id
    ).first()
    if project is None:
        raise HTTPException(status_code=404, detail="Casting project not found.")
    rows = (
        db.query(CastingApplication, User.full_name)
        .join(User, CastingApplication.artist_user_id == User.id)
        .filter(
            CastingApplication.project_id == project_id,
            CastingApplication.status != "withdrawn",
            User.is_active.is_(True),
        )
        .order_by(CastingApplication.id.desc())
        .limit(100)
        .all()
    )
    return [
        HirerApplicationResponse(
            id=application.id,
            project_id=application.project_id,
            artist_user_id=application.artist_user_id,
            message=application.message,
            status=application.status,
            created_at=application.created_at,
            artist_name=artist_name,
            audition=_audition_response(db, application.id),
        )
        for application, artist_name in rows
    ]



def _audition_response(db: Session, application_id: int):
    invitation = db.query(AuditionInvitation).filter_by(application_id=application_id).first()
    return AuditionInvitationResponse.model_validate(invitation) if invitation else None


@router.put(
    "/{project_id}/applications/{application_id}/audition",
    response_model=AuditionInvitationResponse,
)
def schedule_or_reschedule_audition(
    project_id: int,
    application_id: int,
    payload: AuditionInvitationUpsert,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_hirer(user)
    project = db.query(CastingProject).filter_by(id=project_id, hirer_user_id=user.id).first()
    if project is None:
        raise HTTPException(status_code=404, detail="Casting project not found.")
    application = db.query(CastingApplication).filter_by(
        id=application_id, project_id=project_id
    ).first()
    if application is None:
        raise HTTPException(status_code=404, detail="Application not found.")
    if application.status not in {"submitted", "shortlisted"}:
        raise HTTPException(status_code=409, detail="Auditions can only be scheduled for submitted or shortlisted applications.")
    if payload.scheduled_at.tzinfo is None or payload.scheduled_at.utcoffset() is None:
        raise HTTPException(status_code=422, detail="Audition date and time must include a timezone.")
    scheduled_at = payload.scheduled_at.astimezone(timezone.utc)
    if scheduled_at <= datetime.now(timezone.utc):
        raise HTTPException(status_code=422, detail="Audition date and time must be in the future.")
    location = payload.location.strip() if payload.location and payload.location.strip() else None
    meeting_url = payload.meeting_url.strip() if payload.meeting_url and payload.meeting_url.strip() else None
    if payload.mode == "offline" and not location:
        raise HTTPException(status_code=422, detail="Location is required for an offline audition.")
    if payload.mode == "online":
        if not meeting_url or not meeting_url.startswith("https://"):
            raise HTTPException(status_code=422, detail="A secure HTTPS meeting link is required for an online audition.")
        location = None
    else:
        meeting_url = None
    invitation = db.query(AuditionInvitation).filter_by(application_id=application_id).first()
    if invitation is None:
        invitation = AuditionInvitation(application_id=application_id)
        db.add(invitation)
    invitation.scheduled_at = scheduled_at
    invitation.mode = payload.mode
    invitation.location = location
    invitation.meeting_url = meeting_url
    invitation.instructions = payload.instructions.strip() if payload.instructions and payload.instructions.strip() else None
    invitation.status = "scheduled"
    create_notification(
        db,
        user_id=application.artist_user_id,
        title="Audition scheduled",
        body=f"Your audition for {project.title} has been scheduled. Open the application for details.",
        kind="audition",
        related_type="casting_application",
        related_id=application.id,
    )
    db.commit()
    db.refresh(invitation)
    return invitation


@router.delete(
    "/{project_id}/applications/{application_id}/audition",
    response_model=AuditionInvitationResponse,
)
def cancel_audition(
    project_id: int,
    application_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_hirer(user)
    project = db.query(CastingProject).filter_by(id=project_id, hirer_user_id=user.id).first()
    if project is None:
        raise HTTPException(status_code=404, detail="Casting project not found.")
    application = db.query(CastingApplication).filter_by(id=application_id, project_id=project_id).first()
    if application is None:
        raise HTTPException(status_code=404, detail="Application not found.")
    invitation = db.query(AuditionInvitation).filter_by(application_id=application_id).first()
    if invitation is None:
        raise HTTPException(status_code=404, detail="Audition invitation not found.")
    if invitation.status != "cancelled":
        invitation.status = "cancelled"
        create_notification(
            db,
            user_id=application.artist_user_id,
            title="Audition cancelled",
            body=f"The audition for {project.title} has been cancelled.",
            kind="audition",
            related_type="casting_application",
            related_id=application.id,
        )
        db.commit()
        db.refresh(invitation)
    return invitation



class CastingProjectReportCreate(BaseModel):
    reason: str = Field(min_length=3, max_length=40)
    details: str | None = Field(default=None, max_length=1000)


class CastingProjectReportResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    project_id: int
    reason: str
    details: str | None
    status: str
    created_at: datetime


@router.post("/{project_id}/report", response_model=CastingProjectReportResponse,
             status_code=status.HTTP_201_CREATED)
def report_casting_project(
    project_id: int,
    payload: CastingProjectReportCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    project = db.get(CastingProject, project_id)
    if project is None:
        raise HTTPException(status_code=404, detail="Casting project not found.")
    reason = payload.reason.strip().lower()
    allowed_reasons = {
        "scam", "upfront_fee", "off_platform_contact",
        "misleading_listing", "harassment", "other",
    }
    if reason not in allowed_reasons:
        raise HTTPException(status_code=422, detail="Choose a valid project report reason.")
    existing = db.query(CastingProjectReport).filter_by(
        project_id=project.id, reporter_user_id=user.id
    ).first()
    if existing is not None:
        raise HTTPException(status_code=409, detail="You have already reported this casting project.")
    report = CastingProjectReport(
        project_id=project.id,
        reporter_user_id=user.id,
        reason=reason,
        details=payload.details.strip() if payload.details and payload.details.strip() else None,
    )
    db.add(report)
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(status_code=409, detail="You have already reported this casting project.") from exc
    db.refresh(report)
    return report
