import hashlib
import os
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from sqlalchemy import func, or_, select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session

from .ai_engine import profile_coaching, score_artist_for_project
from .ai_provider import (
    ai_provider_is_configured, enhance_audition_preparation,
    enhance_casting_brief, enhance_profile_coaching,
)
from .database import get_db
from .dependencies import get_current_user
from .models import (
    ArtistProfile, ArtistProfileBio, ArtistProfileDetails, CastingApplication,
    AuthLoginAttempt, CastingProject, HirerProfile, PortfolioItem, ArtistProfileVisibility, User,
)

router = APIRouter(prefix="/api/v1/ai", tags=["AI assistant"])

AI_RATE_LIMIT_REQUESTS = int(os.getenv("AI_RATE_LIMIT_REQUESTS", "60"))
AI_RATE_LIMIT_WINDOW_SECONDS = int(os.getenv("AI_RATE_LIMIT_WINDOW_SECONDS", "60"))


def _enforce_ai_rate_limit(user: User, db: Session) -> None:
    """Apply a shared-database per-user AI request limit across API workers."""
    if AI_RATE_LIMIT_REQUESTS < 1 or AI_RATE_LIMIT_WINDOW_SECONDS < 1:
        raise RuntimeError("AI rate-limit settings must be positive integers.")
    # User IDs are internal identifiers; hash them so the limiter key is not
    # stored as a directly readable account identifier.
    bucket_key = hashlib.sha256(f"jarvis-ai-user:{user.id}".encode("utf-8")).hexdigest()
    now = datetime.now(timezone.utc)
    values = {
        "bucket_key": bucket_key,
        "window_started_at": now,
        "failed_attempts": 0,
        "blocked_until": None,
    }
    table = AuthLoginAttempt.__table__
    dialect = db.get_bind().dialect.name
    if dialect == "postgresql":
        statement = pg_insert(table).values(**values).on_conflict_do_nothing(
            index_elements=["bucket_key"]
        )
    elif dialect == "sqlite":
        statement = sqlite_insert(table).values(**values).on_conflict_do_nothing(
            index_elements=["bucket_key"]
        )
    else:
        raise RuntimeError("AI rate limiting requires PostgreSQL or SQLite.")
    db.execute(statement)
    bucket = db.scalar(
        select(AuthLoginAttempt)
        .where(AuthLoginAttempt.bucket_key == bucket_key)
        .with_for_update()
    )
    if bucket is None:
        db.rollback()
        raise RuntimeError("Unable to initialize AI rate-limit bucket.")

    window_start = bucket.window_started_at
    if window_start.tzinfo is None:
        window_start = window_start.replace(tzinfo=timezone.utc)
    elapsed = (now - window_start).total_seconds()
    if elapsed >= AI_RATE_LIMIT_WINDOW_SECONDS:
        bucket.window_started_at = now
        bucket.failed_attempts = 0
    bucket.failed_attempts += 1
    if bucket.failed_attempts > AI_RATE_LIMIT_REQUESTS:
        current_start = bucket.window_started_at
        if current_start.tzinfo is None:
            current_start = current_start.replace(tzinfo=timezone.utc)
        retry_after = max(
            1, int(AI_RATE_LIMIT_WINDOW_SECONDS - (now - current_start).total_seconds())
        )
        db.commit()
        raise HTTPException(
            status_code=429,
            detail="Too many AI requests. Please try again shortly.",
            headers={"Retry-After": str(retry_after)},
        )
    db.commit()




@router.get("/status")
def ai_status(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    _enforce_ai_rate_limit(user, db)
    """Report safe capability status without exposing provider secrets or model IDs."""
    return {
        "local_brain": "ready",
        "external_provider_configured": ai_provider_is_configured(),
        "external_provider_calls_require_opt_in": True,
        "capabilities": [
            "artist_casting_recommendations",
            "hirer_artist_matching",
            "profile_coaching",
            "casting_brief_coaching",
            "audition_preparation",
        ],
        "decision_policy": "AI suggestions only; no automated hiring, rejection, or audition scoring.",
    }


@router.get("/recommendations")
def artist_recommendations(
    limit: int = Query(default=20, ge=1, le=50),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    _enforce_ai_rate_limit(user, db)
    profile = db.query(ArtistProfile).filter_by(user_id=user.id).first()
    portfolio_count = db.query(PortfolioItem).filter_by(
        artist_user_id=user.id, is_public=True
    ).count()
    details = db.query(ArtistProfileDetails).filter_by(artist_user_id=user.id).first()
    bio = db.query(ArtistProfileBio).filter_by(artist_user_id=user.id).first()
    now = datetime.now(timezone.utc)
    projects = (
        db.query(CastingProject)
        .join(User, CastingProject.hirer_user_id == User.id)
        .filter(
            CastingProject.status == "open",
            User.is_active.is_(True),
            or_(CastingProject.deadline.is_(None), CastingProject.deadline > now),
            # Do not recommend castings this artist has already applied to.
            ~db.query(CastingApplication.id).filter(
                CastingApplication.project_id == CastingProject.id,
                CastingApplication.artist_user_id == user.id,
            ).exists(),
        )
        .order_by(CastingProject.created_at.desc())
        .limit(200)
        .all()
    )
    results = []
    for project in projects:
        score, reasons = score_artist_for_project(
            artist_category=profile.category if profile else None,
            artist_city=profile.city if profile else None,
            portfolio_count=portfolio_count,
            project_category=project.category,
            project_city=project.city,
            project_text=" ".join(filter(None, [
                project.title, project.category, project.description, project.audition_details
            ])),
            artist_skills=details.skills if details else None,
            artist_languages=bio.languages if bio else None,
        )
        results.append({
            "project": {
                "id": project.id, "title": project.title,
                "category": project.category, "city": project.city,
                "compensation": project.compensation,
                "deadline": project.deadline, "status": project.status,
            },
            "match_score": score,
            "reasons": reasons,
        })
    results.sort(key=lambda item: (item["match_score"], item["project"]["id"]), reverse=True)
    return {"engine": "jarvis-local-match-v2", "recommendations": results[:limit],
            "notice": "AI-assisted suggestions only. Artists should review each casting before applying."}


@router.get("/projects/{project_id}/matches")
def hirer_artist_matches(
    project_id: int,
    limit: int = Query(default=30, ge=1, le=50),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")
    _enforce_ai_rate_limit(user, db)
    project = db.query(CastingProject).filter_by(
        id=project_id, hirer_user_id=user.id
    ).first()
    if project is None:
        raise HTTPException(status_code=404, detail="Casting project not found.")
    rows = (
        db.query(CastingApplication, User, ArtistProfile)
        .join(User, CastingApplication.artist_user_id == User.id)
        .outerjoin(ArtistProfile, ArtistProfile.user_id == User.id)
        .filter(
            CastingApplication.project_id == project_id,
            CastingApplication.status != "withdrawn",
            User.is_active.is_(True),
        )
        .all()
    )
    artist_ids = [artist.id for _, artist, _ in rows]
    portfolio_counts = {}
    artist_details = {}
    artist_bios = {}
    if artist_ids:
        artist_details = {
            item.artist_user_id: item
            for item in db.query(ArtistProfileDetails)
            .filter(ArtistProfileDetails.artist_user_id.in_(artist_ids)).all()
        }
        artist_bios = {
            item.artist_user_id: item
            for item in db.query(ArtistProfileBio)
            .filter(ArtistProfileBio.artist_user_id.in_(artist_ids)).all()
        }
    if artist_ids:
        portfolio_rows = (
            db.query(PortfolioItem.artist_user_id, func.count(PortfolioItem.id))
            .filter(PortfolioItem.artist_user_id.in_(artist_ids), PortfolioItem.is_public.is_(True))
            .group_by(PortfolioItem.artist_user_id)
            .all()
        )
        portfolio_counts = {artist_id: count for artist_id, count in portfolio_rows}
    results = []
    for application, artist, profile in rows:
        portfolio_count = portfolio_counts.get(artist.id, 0)
        score, reasons = score_artist_for_project(
            artist_category=profile.category if profile else None,
            artist_city=profile.city if profile else None,
            portfolio_count=portfolio_count,
            project_category=project.category,
            project_city=project.city,
            project_text=" ".join(filter(None, [
                project.title, project.category, project.description, project.audition_details
            ])),
            artist_skills=artist_details[artist.id].skills if artist.id in artist_details else None,
            artist_languages=artist_bios[artist.id].languages if artist.id in artist_bios else None,
        )
        results.append({
            "artist_user_id": artist.id,
            "artist_name": artist.full_name,
            "category": profile.category if profile else None,
            "city": profile.city if profile else None,
            "application_id": application.id,
            "application_status": application.status,
            "match_score": score,
            "reasons": reasons,
        })
    results.sort(key=lambda item: (item["match_score"], item["artist_user_id"]), reverse=True)
    return {"engine": "jarvis-local-match-v2", "matches": results[:limit],
            "notice": "Recommendations do not make hiring decisions. Hirer must review artists fairly."}


@router.get("/projects/{project_id}/discover-matches")
def discover_public_artists(
    project_id: int,
    limit: int = Query(default=30, ge=1, le=50),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Discover opt-in public artist profiles for a hirer's own casting."""
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")
    _enforce_ai_rate_limit(user, db)
    project = db.query(CastingProject).filter_by(
        id=project_id, hirer_user_id=user.id
    ).first()
    if project is None:
        raise HTTPException(status_code=404, detail="Casting project not found.")

    candidates = (
        db.query(User, ArtistProfile)
        .join(ArtistProfile, ArtistProfile.user_id == User.id)
        .outerjoin(
            ArtistProfileVisibility,
            ArtistProfileVisibility.artist_user_id == User.id,
        )
        .filter(
            User.role == "artist",
            User.is_active.is_(True),
            or_(ArtistProfileVisibility.id.is_(None), ArtistProfileVisibility.is_public.is_(True)),
            ~db.query(CastingApplication.id).filter(
                CastingApplication.project_id == project.id,
                CastingApplication.artist_user_id == User.id,
            ).exists(),
        )
        .limit(200)
        .all()
    )
    artist_ids = [artist.id for artist, _ in candidates]
    if not artist_ids:
        return {
            "engine": "jarvis-local-match-v2",
            "matches": [],
            "notice": "Only public profiles are considered. Suggestions do not make hiring decisions.",
        }

    portfolio_counts = dict(
        db.query(PortfolioItem.artist_user_id, func.count(PortfolioItem.id))
        .filter(
            PortfolioItem.artist_user_id.in_(artist_ids),
            PortfolioItem.is_public.is_(True),
        )
        .group_by(PortfolioItem.artist_user_id)
        .all()
    )
    details = {
        item.artist_user_id: item
        for item in db.query(ArtistProfileDetails)
        .filter(ArtistProfileDetails.artist_user_id.in_(artist_ids)).all()
    }
    bios = {
        item.artist_user_id: item
        for item in db.query(ArtistProfileBio)
        .filter(ArtistProfileBio.artist_user_id.in_(artist_ids)).all()
    }

    project_text = " ".join(filter(None, [
        project.title, project.category, project.description, project.audition_details
    ]))
    results = []
    for artist, profile in candidates:
        score, reasons = score_artist_for_project(
            artist_category=profile.category,
            artist_city=profile.city,
            portfolio_count=portfolio_counts.get(artist.id, 0),
            project_category=project.category,
            project_city=project.city,
            project_text=project_text,
            artist_skills=details[artist.id].skills if artist.id in details else None,
            artist_languages=bios[artist.id].languages if artist.id in bios else None,
        )
        results.append({
            "artist_user_id": artist.id,
            "artist_name": artist.full_name,
            "category": profile.category,
            "city": profile.city,
            "match_score": score,
            "reasons": reasons,
        })
    results.sort(key=lambda item: (item["match_score"], item["artist_user_id"]), reverse=True)
    return {
        "engine": "jarvis-local-match-v2",
        "matches": results[:limit],
        "notice": "Only public profiles are considered. Suggestions do not make hiring decisions.",
    }


@router.get("/profile-coach")
def get_profile_coaching(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    allow_external_ai: bool = Query(default=False),
):
    _enforce_ai_rate_limit(user, db)
    if user.role == "artist":
        profile = db.query(ArtistProfile).filter_by(user_id=user.id).first()
        count = db.query(PortfolioItem).filter_by(
            artist_user_id=user.id, is_public=True
        ).count()
        facts = {
            "role": "artist",
            "category": profile.category if profile else None,
            "city": profile.city if profile else None,
            "portfolio_count": count,
            "organization_name": None,
        }
    elif user.role == "hirer":
        hirer = db.query(HirerProfile).filter_by(user_id=user.id).first()
        facts = {
            "role": "hirer",
            "category": None,
            "city": None,
            "portfolio_count": 0,
            "organization_name": hirer.organization_name if hirer else None,
        }
    else:
        raise HTTPException(status_code=403, detail="Artist or hirer account required.")

    local_tips = profile_coaching(**facts)
    # External AI is opt-in per request; local coaching is the privacy-safe default.
    provider_tips = enhance_profile_coaching(**facts) if allow_external_ai else None
    if provider_tips:
        return {
            "engine": "jarvis-provider-assisted-coach-v1",
            "provider_enhanced": True,
            "tips": provider_tips,
            "notice": "AI suggestions are optional guidance. Review them before acting.",
        }
    return {
        "engine": "jarvis-local-coach-v1",
        "provider_enhanced": False,
        "tips": local_tips,
        "notice": "Local coaching is available; configure an AI provider to enable enhanced suggestions.",
    }



class CastingBriefCoachInput(BaseModel):
    title: str = Field(min_length=3, max_length=120)
    category: str = Field(min_length=2, max_length=80)
    description: str = Field(min_length=20, max_length=2000)
    city: str | None = Field(default=None, max_length=100)
    compensation: str | None = Field(default=None, max_length=160)
    audition_details: str | None = Field(default=None, max_length=500)
    allow_external_ai: bool = Field(default=False)


@router.post("/casting-brief-coach")
def coach_casting_brief(
    payload: CastingBriefCoachInput,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Hirer-invoked AI drafting help; does not publish or change a casting."""
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")
    _enforce_ai_rate_limit(user, db)

    facts = payload.model_dump() if hasattr(payload, "model_dump") else payload.dict()
    allow_external_ai = facts.pop("allow_external_ai", False)
    enhanced = enhance_casting_brief(**facts) if allow_external_ai else None
    if enhanced:
        return {
            "engine": "jarvis-provider-casting-coach-v1",
            "provider_enhanced": True,
            **enhanced,
            "notice": "AI-generated draft only. Review every detail before saving or publishing.",
        }

    checklist = []
    if not payload.city:
        checklist.append("Add the work location or state clearly if the role is remote.")
    if not payload.compensation:
        checklist.append("State compensation or explain whether the role is unpaid.")
    if not payload.audition_details:
        checklist.append("Explain audition format, submission method and expected timeline.")
    checklist.append("Describe role-specific skills and responsibilities in clear, job-related terms.")
    return {
        "engine": "jarvis-local-casting-coach-v1",
        "provider_enhanced": False,
        "suggested_title": payload.title.strip(),
        "improved_description": payload.description.strip(),
        "checklist": checklist[:5],
        "fairness_notes": ["Use only role-relevant criteria and review every applicant fairly."],
        "notice": "Local drafting guidance is available. Configure an AI provider for enhanced rewriting.",
    }



class AuditionPreparationInput(BaseModel):
    role_name: str = Field(min_length=2, max_length=120)
    category: str = Field(min_length=2, max_length=80)
    script_excerpt: str = Field(min_length=10, max_length=2000)
    audition_format: str = Field(min_length=2, max_length=80)
    experience_level: str | None = Field(default=None, max_length=60)
    allow_external_ai: bool = Field(default=False)


@router.post("/audition-preparation")
def prepare_audition(
    payload: AuditionPreparationInput,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Artist-requested preparation support; never evaluates or selects an artist."""
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    _enforce_ai_rate_limit(user, db)

    facts = payload.model_dump() if hasattr(payload, "model_dump") else payload.dict()
    allow_external_ai = facts.pop("allow_external_ai", False)
    enhanced = enhance_audition_preparation(**facts) if allow_external_ai else None
    if enhanced:
        return {
            "engine": "jarvis-provider-audition-coach-v1",
            "provider_enhanced": True,
            **enhanced,
            "notice": "Preparation guidance only. This is not an audition score or selection prediction.",
        }

    return {
        "engine": "jarvis-local-audition-coach-v1",
        "provider_enhanced": False,
        "role_understanding": (
            f"Prepare the {payload.role_name.strip()} role in the {payload.category.strip()} category. "
            "Identify the character's objective, circumstances, obstacles and emotional changes."
        ),
        "preparation_plan": [
            "Read the script aloud twice and mark the character's objective and key changes.",
            "Break the scene into beats; note what changes the character's approach in each beat.",
            "Rehearse once for meaning, once for vocal clarity, and once with natural movement.",
            "Record a practice take and review framing, sound, pacing and whether every line is clear.",
        ],
        "practice_prompts": [
            "What does the character want in this scene, and why now?",
            "What changes from the beginning to the end of the scene?",
            "Try the scene with a different intention while keeping the written facts unchanged.",
        ],
        "performance_tips": [
            "Make clear, specific choices rather than exaggerating every emotion.",
            "Keep diction understandable and allow pauses to feel intentional.",
            "Follow the audition brief and keep the recording within its requested duration.",
        ],
        "self_review_checklist": [
            "Can the dialogue be heard clearly without background noise?",
            "Does the performance communicate a clear objective?",
            "Are the framing, lighting and file format suitable for the brief?",
            "Have you followed all submission instructions and deadlines?",
        ],
        "notice": "Local preparation guidance only. This is not an audition score or selection prediction.",
    }
