from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import ArtistProfileVisibility, User

router = APIRouter(prefix="/api/v1/profile/artist", tags=["artist profile visibility"])


class ArtistProfileVisibilityUpdate(BaseModel):
    is_public: bool


class ArtistProfileVisibilityResponse(BaseModel):
    is_public: bool


def require_artist(user: User) -> None:
    if user.role != "artist":
        from fastapi import HTTPException
        raise HTTPException(status_code=403, detail="Artist account required.")


@router.get("/visibility", response_model=ArtistProfileVisibilityResponse)
def get_artist_profile_visibility(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_artist(user)
    setting = db.query(ArtistProfileVisibility).filter_by(artist_user_id=user.id).first()
    return ArtistProfileVisibilityResponse(is_public=setting.is_public if setting else True)


@router.put("/visibility", response_model=ArtistProfileVisibilityResponse)
def update_artist_profile_visibility(
    payload: ArtistProfileVisibilityUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_artist(user)
    setting = db.query(ArtistProfileVisibility).filter_by(artist_user_id=user.id).first()
    if setting is None:
        setting = ArtistProfileVisibility(artist_user_id=user.id, is_public=payload.is_public)
        db.add(setting)
    else:
        setting.is_public = payload.is_public
    db.commit()
    db.refresh(setting)
    return ArtistProfileVisibilityResponse(is_public=setting.is_public)
