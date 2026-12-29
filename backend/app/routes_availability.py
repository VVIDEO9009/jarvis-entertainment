from datetime import date, timedelta

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import ArtistAvailability, User

router = APIRouter(prefix="/api/v1/artist/availability", tags=["artist availability"])


class AvailabilityUpsert(BaseModel):
    available_date: date
    status: str = Field(pattern="^(available|unavailable)$")
    note: str | None = Field(default=None, max_length=500)


class AvailabilityResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    available_date: date
    status: str
    note: str | None


def require_artist(user: User) -> None:
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")


@router.get("", response_model=list[AvailabilityResponse])
def list_availability(
    start_date: date = Query(default_factory=date.today),
    end_date: date | None = None,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_artist(user)
    end = end_date or (start_date + timedelta(days=90))
    if end < start_date or (end - start_date).days > 366:
        raise HTTPException(status_code=422, detail="Date range must be between 1 and 366 days.")
    return (
        db.query(ArtistAvailability)
        .filter(
            ArtistAvailability.artist_user_id == user.id,
            ArtistAvailability.available_date >= start_date,
            ArtistAvailability.available_date <= end,
        )
        .order_by(ArtistAvailability.available_date.asc())
        .all()
    )


@router.put("", response_model=AvailabilityResponse)
def set_availability(
    payload: AvailabilityUpsert,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_artist(user)
    if payload.available_date < date.today():
        raise HTTPException(status_code=422, detail="Past dates cannot be changed.")
    if payload.available_date > date.today() + timedelta(days=366):
        raise HTTPException(status_code=422, detail="Availability can only be set up to one year ahead.")
    row = db.query(ArtistAvailability).filter_by(
        artist_user_id=user.id, available_date=payload.available_date
    ).first()
    if row is None:
        row = ArtistAvailability(
            artist_user_id=user.id,
            available_date=payload.available_date,
            status=payload.status,
            note=payload.note.strip() if payload.note else None,
        )
        db.add(row)
    else:
        row.status = payload.status
        row.note = payload.note.strip() if payload.note else None
    db.commit()
    db.refresh(row)
    return row


@router.delete("/{availability_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_availability(
    availability_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_artist(user)
    row = db.query(ArtistAvailability).filter_by(
        id=availability_id, artist_user_id=user.id
    ).first()
    if row is None:
        raise HTTPException(status_code=404, detail="Availability entry not found.")
    db.delete(row)
    db.commit()
    return None
