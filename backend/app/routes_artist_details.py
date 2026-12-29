from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import ArtistProfileDetails, User

router = APIRouter(prefix="/api/v1/profile/artist", tags=["artist profile details"])


class ArtistProfileDetailsUpdate(BaseModel):
    experience_years: int = Field(ge=0, le=60)
    skills: str | None = Field(default=None, max_length=1200)
    bio: str | None = Field(default=None, max_length=1500)
    languages: str | None = Field(default=None, max_length=500)


class ArtistProfileDetailsResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    experience_years: int
    skills: str | None
    bio: str | None
    languages: str | None


def require_artist(user: User) -> None:
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")


@router.get("/details", response_model=ArtistProfileDetailsResponse)
def get_artist_profile_details(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_artist(user)
    details = db.query(ArtistProfileDetails).filter_by(artist_user_id=user.id).first()
    if details is None:
        return ArtistProfileDetailsResponse(experience_years=0, skills=None, bio=None, languages=None)
    return details


@router.put("/details", response_model=ArtistProfileDetailsResponse)
def update_artist_profile_details(
    payload: ArtistProfileDetailsUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_artist(user)
    details = db.query(ArtistProfileDetails).filter_by(artist_user_id=user.id).first()
    if details is None:
        details = ArtistProfileDetails(artist_user_id=user.id)
        db.add(details)
    details.experience_years = payload.experience_years
    details.skills = payload.skills.strip() if payload.skills and payload.skills.strip() else None
    details.bio = payload.bio.strip() if payload.bio and payload.bio.strip() else None
    details.languages = payload.languages.strip() if payload.languages and payload.languages.strip() else None
    db.commit()
    db.refresh(details)
    return details
