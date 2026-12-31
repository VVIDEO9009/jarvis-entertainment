from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import ArtistProfile, HirerProfile, PhotoVerification, UploadedMedia, User, UserProfilePhoto

router = APIRouter(prefix="/api/v1", tags=["profiles"])

PROFILE_IMAGE_MIME_TYPES = {"image/jpeg", "image/png", "image/webp"}


class ProfileUserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    full_name: str
    email: str
    phone: str | None
    role: str
    profile_photo_url: str | None = None
    is_verified: bool = False


class ArtistProfileUpdate(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    phone: str | None = Field(default=None, max_length=20)
    category: str | None = Field(default=None, max_length=80)
    city: str | None = Field(default=None, max_length=100)


class HirerProfileUpdate(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    phone: str | None = Field(default=None, max_length=20)
    organization_name: str | None = Field(default=None, max_length=160)
    organization_type: str | None = Field(default=None, max_length=100)


class ArtistProfileResponse(BaseModel):
    user: ProfileUserResponse
    category: str | None
    city: str | None


class HirerProfileResponse(BaseModel):
    user: ProfileUserResponse
    organization_name: str | None
    organization_type: str | None


@router.get("/profile/me")
def read_my_profile(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    photo = db.query(UserProfilePhoto).filter_by(user_id=user.id).first()
    photo_url = f"/api/v1/portfolio/uploads/{photo.uploaded_media_id}" if photo else None
    verification = db.query(PhotoVerification).filter_by(user_id=user.id).first()
    user_response = ProfileUserResponse.model_validate(user).model_copy(
        update={
            "profile_photo_url": photo_url,
            "is_verified": bool(verification and verification.status == "approved"),
        }
    )
    if user.role == "artist":
        profile = db.query(ArtistProfile).filter_by(user_id=user.id).first()
        if profile is None:
            raise HTTPException(status_code=404, detail="Artist profile not found.")
        return ArtistProfileResponse(
            user=user_response,
            category=profile.category,
            city=profile.city,
        )
    if user.role == "hirer":
        profile = db.query(HirerProfile).filter_by(user_id=user.id).first()
        if profile is None:
            raise HTTPException(status_code=404, detail="Hirer profile not found.")
        return HirerProfileResponse(
            user=user_response,
            organization_name=profile.organization_name,
            organization_type=profile.organization_type,
        )
    raise HTTPException(status_code=403, detail="Unsupported account role.")


class ProfilePhotoUpdate(BaseModel):
    upload_id: int = Field(gt=0)


@router.put("/profile/photo")
def update_profile_photo(
    payload: ProfilePhotoUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    media = db.query(UploadedMedia).filter_by(
        id=payload.upload_id, owner_user_id=user.id
    ).first()
    if media is None:
        raise HTTPException(status_code=404, detail="Uploaded image not found.")
    if media.mime_type not in PROFILE_IMAGE_MIME_TYPES:
        raise HTTPException(status_code=422, detail="Profile photos must be JPEG, PNG, or WEBP images.")
    photo = db.query(UserProfilePhoto).filter_by(user_id=user.id).first()
    photo_changed = photo is None or photo.uploaded_media_id != media.id
    if photo is None:
        photo = UserProfilePhoto(user_id=user.id, uploaded_media_id=media.id)
        db.add(photo)
    elif photo_changed:
        photo.uploaded_media_id = media.id
    if photo_changed:
        # A previously approved identity photo no longer matches the current profile photo.
        verification = db.query(PhotoVerification).filter_by(user_id=user.id).first()
        if verification is not None and verification.status == "approved":
            # Preserve the review record, but invalidate approval for the replaced photo.
            verification.status = "rejected"
            verification.review_note = "Profile photo changed; submit a new photo verification request."
            verification.reviewed_by = None
    db.commit()
    return {"profile_photo_url": f"/api/v1/portfolio/uploads/{media.id}"}


@router.delete("/profile/photo", status_code=204)
def delete_profile_photo(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    photo = db.query(UserProfilePhoto).filter_by(user_id=user.id).first()
    if photo is not None:
        db.delete(photo)
        db.commit()

@router.put("/profile/artist", response_model=ArtistProfileResponse)
def update_artist_profile(
    payload: ArtistProfileUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")
    profile = db.query(ArtistProfile).filter_by(user_id=user.id).first()
    if profile is None:
        raise HTTPException(status_code=404, detail="Artist profile not found.")
    user.full_name = payload.full_name.strip()
    user.phone = payload.phone.strip() if payload.phone else None
    profile.category = payload.category.strip() if payload.category else None
    profile.city = payload.city.strip() if payload.city else None
    db.commit()
    db.refresh(user)
    db.refresh(profile)
    return ArtistProfileResponse(
        user=ProfileUserResponse.model_validate(user),
        category=profile.category,
        city=profile.city,
    )


@router.put("/profile/hirer", response_model=HirerProfileResponse)
def update_hirer_profile(
    payload: HirerProfileUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")
    profile = db.query(HirerProfile).filter_by(user_id=user.id).first()
    if profile is None:
        raise HTTPException(status_code=404, detail="Hirer profile not found.")
    user.full_name = payload.full_name.strip()
    user.phone = payload.phone.strip() if payload.phone else None
    profile.organization_name = (
        payload.organization_name.strip() if payload.organization_name else None
    )
    profile.organization_type = (
        payload.organization_type.strip() if payload.organization_type else None
    )
    db.commit()
    db.refresh(user)
    db.refresh(profile)
    return HirerProfileResponse(
        user=ProfileUserResponse.model_validate(user),
        organization_name=profile.organization_name,
        organization_type=profile.organization_type,
    )
