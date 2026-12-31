from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy import func
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import ArtistFollow, ArtistProfileVisibility, User

router = APIRouter(prefix="/api/v1/profile/artists", tags=["artist social"])


class ArtistSocialStats(BaseModel):
    artist_user_id: int
    followers_count: int
    fans_count: int
    is_following: bool


def _visible_artist(artist_user_id: int, viewer: User, db: Session) -> User:
    artist = db.query(User).filter(
        User.id == artist_user_id,
        User.role == "artist",
        User.is_active.is_(True),
    ).first()
    if artist is None:
        raise HTTPException(status_code=404, detail="Artist profile not found.")

    visibility = db.query(ArtistProfileVisibility).filter_by(
        artist_user_id=artist.id
    ).first()
    if viewer.id != artist.id and visibility is not None and not visibility.is_public:
        raise HTTPException(status_code=404, detail="Artist profile not found.")
    return artist


def _stats(artist: User, viewer: User, db: Session) -> ArtistSocialStats:
    followers = db.query(func.count(ArtistFollow.id)).filter(
        ArtistFollow.artist_user_id == artist.id
    ).scalar() or 0
    fans = (
        db.query(func.count(ArtistFollow.id))
        .join(User, User.id == ArtistFollow.follower_user_id)
        .filter(
            ArtistFollow.artist_user_id == artist.id,
            User.role == "artist",
            User.is_active.is_(True),
        )
        .scalar()
        or 0
    )
    following = db.query(ArtistFollow.id).filter_by(
        artist_user_id=artist.id,
        follower_user_id=viewer.id,
    ).first() is not None
    return ArtistSocialStats(
        artist_user_id=artist.id,
        followers_count=followers,
        fans_count=fans,
        is_following=following,
    )


@router.get("/{artist_user_id}/social", response_model=ArtistSocialStats)
def get_artist_social_stats(
    artist_user_id: int,
    viewer: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    artist = _visible_artist(artist_user_id, viewer, db)
    return _stats(artist, viewer, db)


@router.post("/{artist_user_id}/follow", response_model=ArtistSocialStats)
def follow_artist(
    artist_user_id: int,
    viewer: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    artist = _visible_artist(artist_user_id, viewer, db)
    if viewer.id == artist.id:
        raise HTTPException(status_code=400, detail="You cannot follow your own profile.")

    existing = db.query(ArtistFollow).filter_by(
        artist_user_id=artist.id,
        follower_user_id=viewer.id,
    ).first()
    if existing is None:
        db.add(ArtistFollow(artist_user_id=artist.id, follower_user_id=viewer.id))
        try:
            db.commit()
        except Exception:
            db.rollback()
            # A concurrent follow may have inserted the unique pair first.
            existing = db.query(ArtistFollow).filter_by(
                artist_user_id=artist.id,
                follower_user_id=viewer.id,
            ).first()
            if existing is None:
                raise
    return _stats(artist, viewer, db)


@router.delete("/{artist_user_id}/follow", response_model=ArtistSocialStats)
def unfollow_artist(
    artist_user_id: int,
    viewer: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    artist = _visible_artist(artist_user_id, viewer, db)
    if viewer.id == artist.id:
        raise HTTPException(status_code=400, detail="You cannot unfollow your own profile.")

    db.query(ArtistFollow).filter_by(
        artist_user_id=artist.id,
        follower_user_id=viewer.id,
    ).delete(synchronize_session=False)
    db.commit()
    return _stats(artist, viewer, db)
