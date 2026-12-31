from datetime import datetime, timezone
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from sqlalchemy import func, or_
from sqlalchemy.orm import Session

from .ai_engine import (
    audition_preparation, profile_coaching, profile_completion, score_artist_for_project,
)
from .ai_provider import enhance_casting_brief, enhance_casting_matches
from .database import get_db
from .dependencies import get_current_user
from .models import (
    ArtistProfile, ArtistProfileBio, ArtistProfileDetails, CastingApplication,
    CastingProject, HirerProfile, PortfolioItem, User,
)

router = APIRouter(prefix="/api/v1/ai", tags=["AI assistant"])


class AuditionPrepRequest(BaseModel):
    audition_brief: str | None = Field(default=None, max_length=1200)
    audition_format: Literal["online", "offline"] = "online"
    duration_minutes: int = Field(default=10, ge=1, le=30)


@router.get("/recommendations")
def artist_recommendations(
    limit: int = Query(default=20, ge=1, le=50),
    use_external_ai: bool = Query(
        default=False,
        description="Opt in to privacy-minimized external AI reranking for this request only.",
    ),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    profile = db.query(ArtistProfile).filter_by(user_id=user.id).first()
    portfolio_count = db.query(PortfolioItem).filter_by(
        artist_user_id=user.id, is_public=True
    ).count()
    projects = (
        db.query(CastingProject)
        .join(User, CastingProject.hirer_user_id == User.id)
        .filter(
            CastingProject.status == "open",
            User.is_active.is_(True),
            or_(CastingProject.deadline.is_(None), CastingProject.deadline > datetime.now(timezone.utc)),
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
            project_text=project.title + " " + project.description,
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

    engine = "jarvis-local-match-v1"
    provider_enhanced = False
    if use_external_ai and results:
        ranked = enhance_casting_matches(
            context={
                "casting_category": profile.category if profile else "",
                "casting_city": profile.city if profile else "",
            },
            candidates=[
                {
                    "candidate_ref": index,
                    "artist_category": profile.category if profile else "",
                    "artist_city": profile.city if profile else "",
                    "portfolio_count": portfolio_count,
                    "casting_title": item["project"]["title"],
                    "casting_category": item["project"]["category"],
                    "casting_city": item["project"]["city"],
                }
                for index, item in enumerate(results)
            ],
        )
        if ranked:
            for match in ranked:
                item = results[match["candidate_ref"]]
                item["match_score"] = match["score"]
                item["reasons"] = match["reasons"]
            engine = "jarvis-provider-assisted-match-v1"
            provider_enhanced = True

    results.sort(key=lambda item: (item["match_score"], item["project"]["id"]), reverse=True)
    return {
        "engine": engine,
        "provider_enhanced": provider_enhanced,
        "recommendations": results[:limit],
        "notice": "Suggestions are advisory only. Artists should review each casting before applying.",
    }


@router.get("/projects/{project_id}/matches")
def hirer_artist_matches(
    project_id: int,
    limit: int = Query(default=30, ge=1, le=50),
    use_external_ai: bool = Query(
        default=False,
        description="Opt in to privacy-minimized external AI reranking for this request only.",
    ),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")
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
    if artist_ids:
        portfolio_counts = dict(
            db.query(PortfolioItem.artist_user_id, func.count(PortfolioItem.id))
            .filter(
                PortfolioItem.artist_user_id.in_(artist_ids),
                PortfolioItem.is_public.is_(True),
            )
            .group_by(PortfolioItem.artist_user_id)
            .all()
        )
    results = []
    for application, artist, profile in rows:
        portfolio_count = portfolio_counts.get(artist.id, 0)
        score, reasons = score_artist_for_project(
            artist_category=profile.category if profile else None,
            artist_city=profile.city if profile else None,
            portfolio_count=portfolio_count,
            project_category=project.category,
            project_city=project.city,
            project_text=project.title + " " + project.description,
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

    engine = "jarvis-local-match-v1"
    provider_enhanced = False
    if use_external_ai and results:
        ranked = enhance_casting_matches(
            context={
                "casting_title": project.title,
                "casting_category": project.category,
                "casting_city": project.city,
            },
            candidates=[
                {
                    "candidate_ref": index,
                    "artist_category": item["category"],
                    "artist_city": item["city"],
                    "portfolio_count": portfolio_counts.get(item["artist_user_id"], 0),
                }
                for index, item in enumerate(results)
            ],
        )
        if ranked:
            for match in ranked:
                item = results[match["candidate_ref"]]
                item["match_score"] = match["score"]
                item["reasons"] = match["reasons"]
            engine = "jarvis-provider-assisted-match-v1"
            provider_enhanced = True

    results.sort(key=lambda item: (item["match_score"], item["artist_user_id"]), reverse=True)
    return {
        "engine": engine,
        "provider_enhanced": provider_enhanced,
        "matches": results[:limit],
        "notice": "Recommendations are advisory only. Hirers must review artists fairly and make all decisions themselves.",
    }


@router.get("/profile-coach")
def get_profile_coaching(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role == "artist":
        profile = db.query(ArtistProfile).filter_by(user_id=user.id).first()
        details = db.query(ArtistProfileDetails).filter_by(artist_user_id=user.id).first()
        bio = db.query(ArtistProfileBio).filter_by(artist_user_id=user.id).first()
        count = db.query(PortfolioItem).filter_by(
            artist_user_id=user.id, is_public=True
        ).count()
        category = profile.category if profile else None
        city = profile.city if profile else None
        experience_years = details.experience_years if details else 0
        skills = details.skills if details else None
        bio_text = bio.bio if bio else None
        languages = bio.languages if bio else None
        tips = profile_coaching(
            role="artist", category=category, city=city, portfolio_count=count,
            experience_years=experience_years, skills=skills, bio=bio_text,
            languages=languages,
        )
        completion = profile_completion(
            category=category, city=city, experience_years=experience_years,
            skills=skills, bio=bio_text, languages=languages, portfolio_count=count,
        )
        return {
            "engine": "jarvis-local-profile-coach-v2",
            "tips": tips,
            **completion,
        }
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Artist or hirer account required.")
    hirer = db.query(HirerProfile).filter_by(user_id=user.id).first()
    tips = profile_coaching(
        role="hirer", category=None, city=None, portfolio_count=0,
        organization_name=hirer.organization_name if hirer else None,
    )
    return {"engine": "jarvis-local-coach-v1", "tips": tips}


@router.post("/audition-prep")
def prepare_for_audition(
    payload: AuditionPrepRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    profile = db.query(ArtistProfile).filter_by(user_id=user.id).first()
    return audition_preparation(
        category=profile.category if profile else None,
        brief=payload.audition_brief,
        audition_format=payload.audition_format,
        duration_minutes=payload.duration_minutes,
    )


class CastingBriefCoachInput(BaseModel):
    title: str = Field(min_length=3, max_length=120)
    category: str = Field(min_length=2, max_length=80)
    description: str = Field(min_length=20, max_length=2000)
    city: str | None = Field(default=None, max_length=100)
    compensation: str | None = Field(default=None, max_length=160)
    audition_details: str | None = Field(default=None, max_length=500)


@router.post("/casting-brief-coach")
def coach_casting_brief(
    payload: CastingBriefCoachInput,
    use_external_ai: bool = Query(
        default=False,
        description="Explicitly opt in to sending redacted draft fields to the configured external AI provider.",
    ),
    user: User = Depends(get_current_user),
):
    """Hirer-invoked drafting help; it never publishes or changes a casting."""
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")

    facts = payload.model_dump() if hasattr(payload, "model_dump") else payload.dict()
    enhanced = enhance_casting_brief(**facts) if use_external_ai else None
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
