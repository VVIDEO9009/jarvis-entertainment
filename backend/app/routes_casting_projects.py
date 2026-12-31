from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import or_
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import AuditionInvitation, CastingApplication, CastingProject, HirerOrganizationVerification, User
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
    created_at: datetime
    hirer_verified: bool = False


def require_hirer(user: User) -> None:
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")


def _casting_project_responses(
    db: Session, projects: list[CastingProject]
) -> list[CastingProjectResponse]:
    """Include the same current verification badge on every project response."""
    if not projects:
        return []
    hirer_ids = {project.hirer_user_id for project in projects}
    verified_ids = {
        row.hirer_user_id
        for row in db.query(HirerOrganizationVerification.hirer_user_id).filter(
            HirerOrganizationVerification.hirer_user_id.in_(hirer_ids),
            HirerOrganizationVerification.status == "approved",
        ).all()
    }
    return [
        CastingProjectResponse.model_validate(project).model_copy(
            update={"hirer_verified": project.hirer_user_id in verified_ids}
        )
        for project in projects
    ]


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
    )
    db.add(project)
    db.commit()
    db.refresh(project)
    return _casting_project_responses(db, [project])[0]


@router.get("/mine", response_model=list[CastingProjectResponse])
def list_my_casting_projects(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_hirer(user)
    projects = (
        db.query(CastingProject)
        .filter(CastingProject.hirer_user_id == user.id)
        .order_by(CastingProject.id.desc())
        .all()
    )
    return _casting_project_responses(db, projects)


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
    query = db.query(CastingProject).join(User, CastingProject.hirer_user_id == User.id).filter(
        CastingProject.status == "open",
        User.is_active.is_(True),
        or_(CastingProject.deadline.is_(None), CastingProject.deadline > datetime.now(timezone.utc)),
    )
    if q and q.strip():
        query = query.filter(CastingProject.title.ilike("%" + q.strip() + "%"))
    if category and category.strip():
        query = query.filter(CastingProject.category.ilike("%" + category.strip() + "%"))
    if city and city.strip():
        query = query.filter(CastingProject.city.ilike("%" + city.strip() + "%"))
    projects = query.order_by(CastingProject.id.desc()).offset(offset).limit(limit).all()
    return _casting_project_responses(db, projects)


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
    db.commit()
    db.refresh(project)
    return _casting_project_responses(db, [project])[0]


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
    return _casting_project_responses(db, [project])[0]
