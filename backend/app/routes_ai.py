from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func, or_
from sqlalchemy.orm import Session

from .ai_engine import profile_coaching, score_artist_for_project
from .ai_provider import enhance_casting_matches, enhance_profile_coaching
from .database import get_db
from .dependencies import get_current_user
from .models import ArtistProfile, CastingApplication, CastingProject, HirerProfile, PortfolioItem, User

router = APIRouter(prefix="/api/v1/ai", tags=["AI assistant"])


@router.get("/recommendations")
def artist_recommendations(
    limit: int = Query(default=20, ge=1, le=50),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    profile = db.query(ArtistProfile).filter_by(user_id=user.id).first()
    portfolio_count = db.query(PortfolioItem).filter_by(
        artist_user_id=user.id, is_public=True
    ).count()
    now = datetime.now(timezone.utc)
    projects = (
        db.query(CastingProject)
        .join(User, CastingProject.hirer_user_id == User.id)
        .filter(
            CastingProject.status == "open",
            User.is_active.is_(True),
            or_(CastingProject.deadline.is_(None), CastingProject.deadline > now),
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
    ai_matches = enhance_casting_matches(
        context={"casting_category": profile.category if profile else "",
                 "casting_title": "Artist casting recommendations",
                 "casting_description": "Find open casting projects relevant to this artist profile.",
                 "casting_city": profile.city if profile else ""},
        candidates=[
            {"candidate_id": item["project"]["id"],
             "artist_category": profile.category if profile else "",
             "artist_city": profile.city if profile else "",
             "portfolio_count": portfolio_count,
             "casting_title": item["project"]["title"],
             "casting_category": item["project"]["category"],
             "casting_city": item["project"]["city"],
             "casting_description": next(
                 (p.description for p in projects if p.id == item["project"]["id"]), ""
             )}
            for item in results
        ],
    )
    if ai_matches:
        ai_by_id = {item["candidate_id"]: item for item in ai_matches}
        for item in results:
            ranked = ai_by_id.get(item["project"]["id"])
            if ranked:
                item["match_score"] = ranked["score"]
                item["reasons"] = ranked["reasons"]
        engine = "jarvis-provider-semantic-match-v1"
    results.sort(key=lambda item: (item["match_score"], item["project"]["id"]), reverse=True)
    return {"engine": engine, "recommendations": results[:limit],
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
    ai_matches = enhance_casting_matches(
        context={"casting_category": project.category, "casting_title": project.title,
                 "casting_description": project.description, "casting_city": project.city},
        candidates=[
            {"candidate_id": item["application_id"],
             "artist_category": item["category"], "artist_city": item["city"],
             "portfolio_count": portfolio_counts.get(item["artist_user_id"], 0)}
            for item in results
        ],
    )
    if ai_matches:
        ai_by_id = {item["candidate_id"]: item for item in ai_matches}
        for item in results:
            ranked = ai_by_id.get(item["application_id"])
            if ranked:
                item["match_score"] = ranked["score"]
                item["reasons"] = ranked["reasons"]
        engine = "jarvis-provider-semantic-match-v1"
    results.sort(key=lambda item: (item["match_score"], item["artist_user_id"]), reverse=True)
    return {"engine": engine, "matches": results[:limit],
            "notice": "Recommendations do not make hiring decisions. Hirer must review artists fairly."}


@router.get("/profile-coach")
def get_profile_coaching(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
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
    provider_tips = enhance_profile_coaching(**facts)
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
