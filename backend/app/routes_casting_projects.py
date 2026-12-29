from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import CastingApplication, CastingProject, User
from .routes_messages import contains_contact_details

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
    query = db.query(CastingProject).join(User, CastingProject.hirer_user_id == User.id).filter(
        CastingProject.status == "open", User.is_active.is_(True)
    )
    if q and q.strip():
        query = query.filter(CastingProject.title.ilike("%" + q.strip() + "%"))
    if category and category.strip():
        query = query.filter(CastingProject.category.ilike("%" + category.strip() + "%"))
    if city and city.strip():
        query = query.filter(CastingProject.city.ilike("%" + city.strip() + "%"))
    return query.order_by(CastingProject.id.desc()).offset(offset).limit(limit).all()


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


class CastingApplicationResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    project_id: int
    artist_user_id: int
    message: str
    status: str
    created_at: datetime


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
        )
        for application, artist_name in rows
    ]
