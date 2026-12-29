from urllib.parse import urlparse

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, ConfigDict, Field, HttpUrl
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import PortfolioItem, User

router = APIRouter(prefix="/api/v1/portfolio", tags=["artist portfolio"])


class PortfolioCreate(BaseModel):
    title: str = Field(min_length=2, max_length=160)
    media_type: str = Field(pattern="^(photo|video|showreel)$")
    media_url: HttpUrl
    description: str | None = Field(default=None, max_length=1000)
    is_public: bool = True


class PortfolioUpdate(PortfolioCreate):
    pass


class PortfolioResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    title: str
    media_type: str
    media_url: str
    description: str | None
    is_public: bool


def require_artist(user: User) -> None:
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")


@router.get("")
def list_my_portfolio(
    user: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    require_artist(user)
    items = (
        db.query(PortfolioItem)
        .filter_by(artist_user_id=user.id)
        .order_by(PortfolioItem.id.desc())
        .all()
    )
    return [PortfolioResponse.model_validate(item) for item in items]


@router.post("", response_model=PortfolioResponse, status_code=status.HTTP_201_CREATED)
def create_portfolio_item(
    payload: PortfolioCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_artist(user)
    item = PortfolioItem(
        artist_user_id=user.id,
        title=payload.title.strip(),
        media_type=payload.media_type,
        media_url=str(payload.media_url),
        description=payload.description.strip() if payload.description else None,
        is_public=payload.is_public,
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


@router.put("/{item_id}", response_model=PortfolioResponse)
def update_portfolio_item(
    item_id: int,
    payload: PortfolioUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_artist(user)
    item = db.query(PortfolioItem).filter_by(
        id=item_id, artist_user_id=user.id
    ).first()
    if item is None:
        raise HTTPException(status_code=404, detail="Portfolio item not found.")
    item.title = payload.title.strip()
    item.media_type = payload.media_type
    item.media_url = str(payload.media_url)
    item.description = payload.description.strip() if payload.description else None
    item.is_public = payload.is_public
    db.commit()
    db.refresh(item)
    return item


@router.delete("/{item_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_portfolio_item(
    item_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    require_artist(user)
    item = db.query(PortfolioItem).filter_by(
        id=item_id, artist_user_id=user.id
    ).first()
    if item is None:
        raise HTTPException(status_code=404, detail="Portfolio item not found.")
    db.delete(item)
    db.commit()
