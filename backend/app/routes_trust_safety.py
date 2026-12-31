from datetime import datetime, timezone
from urllib.parse import urlparse

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .admin_security import get_admin_user
from .database import get_db
from .dependencies import get_current_user
from .models import CastingProject, CastingProjectReport, HirerOrganizationVerification, User

router = APIRouter(tags=["trust and safety"])
REASONS = {"suspicious_payment", "fake_listing", "misleading_details", "off_platform_contact", "other"}


class VerificationSubmission(BaseModel):
    organization_name: str = Field(min_length=2, max_length=160)
    organization_type: str = Field(min_length=2, max_length=80)
    website_url: str = Field(min_length=8, max_length=500)
    public_reference: str = Field(min_length=5, max_length=500)


class VerificationStatus(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    organization_name: str
    organization_type: str
    website_url: str
    status: str
    review_note: str | None
    reviewed_at: datetime | None


class AdminVerificationStatus(VerificationStatus):
    public_reference: str
    hirer_user_id: int
    reviewed_by: int | None


class ProjectReportSubmission(BaseModel):
    reason: str = Field(pattern="^(suspicious_payment|fake_listing|misleading_details|off_platform_contact|other)$")
    details: str | None = Field(default=None, max_length=1000)


class AdminDecision(BaseModel):
    decision: str = Field(pattern="^(approved|rejected|resolved|dismissed)$")
    review_note: str | None = Field(default=None, max_length=500)


def _hirer(user: User) -> None:
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")


@router.get("/api/v1/hirer-verification/me")
def get_my_hirer_verification(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    _hirer(user)
    row = db.query(HirerOrganizationVerification).filter_by(hirer_user_id=user.id).first()
    return row if row is not None else {"status": "not_submitted"}


@router.get("/api/v1/hirer-verification/{hirer_user_id}/public")
def get_public_hirer_verification(hirer_user_id: int, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    row = db.query(HirerOrganizationVerification).filter_by(hirer_user_id=hirer_user_id, status="approved").first()
    if row is None:
        return {"hirer_user_id": hirer_user_id, "verified": False}
    return {
        "hirer_user_id": hirer_user_id,
        "verified": True,
        "organization_name": row.organization_name,
        "organization_type": row.organization_type,
    }


@router.post("/api/v1/hirer-verification", response_model=VerificationStatus, status_code=status.HTTP_201_CREATED)
def submit_hirer_verification(payload: VerificationSubmission, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    _hirer(user)
    parsed = urlparse(payload.website_url.strip())
    if parsed.scheme != "https" or not parsed.hostname or parsed.username or parsed.password:
        raise HTTPException(status_code=422, detail="Provide a valid public HTTPS organization website.")
    existing = db.query(HirerOrganizationVerification).filter_by(hirer_user_id=user.id).first()
    if existing and existing.status == "pending":
        raise HTTPException(status_code=409, detail="Your verification request is already pending.")
    if existing and existing.status == "approved":
        raise HTTPException(status_code=409, detail="Your organization is already verified.")
    if existing:
        existing.organization_name = payload.organization_name.strip()
        existing.organization_type = payload.organization_type.strip()
        existing.website_url = payload.website_url.strip()
        existing.public_reference = payload.public_reference.strip()
        existing.status = "pending"
        existing.review_note = None
        existing.reviewed_by = None
        existing.reviewed_at = None
        existing.updated_at = datetime.now(timezone.utc)
        row = existing
    else:
        row = HirerOrganizationVerification(
            hirer_user_id=user.id,
            organization_name=payload.organization_name.strip(),
            organization_type=payload.organization_type.strip(),
            website_url=payload.website_url.strip(),
            public_reference=payload.public_reference.strip(),
        )
        db.add(row)
    try:
        db.commit()
    except IntegrityError:
        # A concurrent first submission may win the unique hirer_user_id constraint.
        db.rollback()
        raise HTTPException(status_code=409, detail="Your verification request already exists.")
    db.refresh(row)
    return row


@router.post("/api/v1/casting-projects/{project_id}/reports", status_code=status.HTTP_201_CREATED)
def report_casting_project(project_id: int, payload: ProjectReportSubmission, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    project = db.get(CastingProject, project_id)
    if project is None:
        raise HTTPException(status_code=404, detail="Casting project not found.")
    if project.hirer_user_id == user.id:
        raise HTTPException(status_code=409, detail="You cannot report your own casting project.")
    existing = db.query(CastingProjectReport).filter_by(project_id=project_id, reporter_user_id=user.id).first()
    if existing:
        raise HTTPException(status_code=409, detail="You have already reported this casting project.")
    report = CastingProjectReport(
        project_id=project_id, reporter_user_id=user.id,
        reason=payload.reason, details=payload.details.strip() if payload.details else None,
    )
    db.add(report)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="You have already reported this casting project.")
    db.refresh(report)
    return {"id": report.id, "status": report.status, "message": "Report submitted privately for Admin review."}


@router.get("/api/v1/admin/hirer-verifications", response_model=list[AdminVerificationStatus])
def admin_list_hirer_verifications(report_status: str = Query(default="pending", alias="status", pattern="^(pending|approved|rejected|all)$"), limit: int = Query(default=50, ge=1, le=100), offset: int = Query(default=0, ge=0), admin: User = Depends(get_admin_user), db: Session = Depends(get_db)):
    query = db.query(HirerOrganizationVerification)
    if report_status != "all":
        query = query.filter(HirerOrganizationVerification.status == report_status)
    return query.order_by(HirerOrganizationVerification.created_at.asc()).offset(offset).limit(limit).all()


@router.patch("/api/v1/admin/hirer-verifications/{verification_id}", response_model=VerificationStatus)
def admin_review_hirer_verification(verification_id: int, payload: AdminDecision, admin: User = Depends(get_admin_user), db: Session = Depends(get_db)):
    if payload.decision not in {"approved", "rejected"}:
        raise HTTPException(status_code=422, detail="Decision must be approved or rejected.")
    row = db.get(HirerOrganizationVerification, verification_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Verification request not found.")
    if row.status != "pending":
        raise HTTPException(status_code=409, detail="Only pending verification requests can be reviewed.")
    row.status = payload.decision
    row.review_note = payload.review_note.strip() if payload.review_note else None
    row.reviewed_by = admin.id
    row.reviewed_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(row)
    return row


@router.get("/api/v1/admin/casting-project-reports")
def admin_list_project_reports(report_status: str = Query(default="pending", alias="status", pattern="^(pending|resolved|dismissed|all)$"), limit: int = Query(default=50, ge=1, le=100), offset: int = Query(default=0, ge=0), admin: User = Depends(get_admin_user), db: Session = Depends(get_db)):
    query = db.query(CastingProjectReport, CastingProject, User).join(CastingProject, CastingProjectReport.project_id == CastingProject.id).join(User, CastingProjectReport.reporter_user_id == User.id)
    if report_status != "all":
        query = query.filter(CastingProjectReport.status == report_status)
    rows = query.order_by(CastingProjectReport.created_at.asc()).offset(offset).limit(limit).all()
    return [{"id": r.id, "project_id": p.id, "project_title": p.title, "reporter_name": u.full_name, "reason": r.reason, "details": r.details, "status": r.status, "created_at": r.created_at} for r, p, u in rows]


@router.patch("/api/v1/admin/casting-project-reports/{report_id}")
def admin_review_project_report(report_id: int, payload: AdminDecision, admin: User = Depends(get_admin_user), db: Session = Depends(get_db)):
    if payload.decision not in {"resolved", "dismissed"}:
        raise HTTPException(status_code=422, detail="Decision must be resolved or dismissed.")
    row = db.get(CastingProjectReport, report_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Project report not found.")
    if row.status != "pending":
        raise HTTPException(status_code=409, detail="Only pending reports can be reviewed.")
    row.status = payload.decision
    row.admin_decision = payload.decision
    row.admin_note = payload.review_note.strip() if payload.review_note else None
    row.reviewed_by = admin.id
    row.reviewed_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(row)
    return {"id": row.id, "status": row.status, "reviewed_at": row.reviewed_at}
