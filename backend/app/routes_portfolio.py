import os
import uuid
from io import BytesIO
from pathlib import Path

from fastapi import APIRouter, Depends, File, HTTPException, Request, UploadFile, status
from fastapi.responses import JSONResponse, Response
from sqlalchemy import or_
from starlette.concurrency import run_in_threadpool
from PIL import Image, UnidentifiedImageError
from pydantic import BaseModel, ConfigDict, Field, HttpUrl
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .admin_security import get_admin_user
from .models import ArtistProfile, ArtistProfileBio, ArtistProfileDetails, ArtistProfileVisibility, PhotoVerification, PortfolioImageReview, PortfolioItem, UploadedMedia, User, UserProfilePhoto
from .image_safety import scan_image_for_contact_data
from .media_storage import MediaStorageError, get_media_storage

router = APIRouter(prefix="/api/v1/portfolio", tags=["artist portfolio"])

MAX_IMAGE_BYTES = 8 * 1024 * 1024
MAX_VIDEO_BYTES = 100 * 1024 * 1024
ALLOWED_IMAGE_FORMATS = {"JPEG": ("image/jpeg", ".jpg"), "PNG": ("image/png", ".png"), "WEBP": ("image/webp", ".webp")}
PRIVATE_UPLOAD_DIR = Path(
    os.getenv(
        "UPLOAD_STORAGE_DIR",
        str(Path(__file__).resolve().parent.parent / "private_uploads"),
    )
).expanduser().resolve()
QUARANTINE_DIR = PRIVATE_UPLOAD_DIR / "quarantine"


def _safe_media_path(storage_name: str) -> Path:
    """Resolve a database media name without allowing traversal or symlink escape."""
    if not storage_name or storage_name in {".", ".."} or Path(storage_name).name != storage_name:
        raise ValueError("Invalid media storage name.")
    candidate = PRIVATE_UPLOAD_DIR / storage_name
    if candidate.parent.resolve() != PRIVATE_UPLOAD_DIR:
        raise ValueError("Invalid media storage location.")
    if candidate.is_symlink():
        raise ValueError("Symlink media files are not served.")
    return candidate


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


class UploadResponse(BaseModel):
    upload_id: int
    media_url: str
    mime_type: str
    max_size_bytes: int


def require_artist(user: User) -> None:
    if user.role != "artist":
        raise HTTPException(status_code=403, detail="Artist account required.")


def require_hirer(user: User) -> None:
    if user.role != "hirer":
        raise HTTPException(status_code=403, detail="Hirer account required.")


@router.post("/upload", response_model=UploadResponse, status_code=status.HTTP_201_CREATED)
async def upload_portfolio_image(
    request: Request,
    file: UploadFile = File(...),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Store a validated image privately for an artist or hirer account."""
    if user.role not in {"artist", "hirer"}:
        raise HTTPException(status_code=403, detail="A member profile is required.")
    data = await file.read(MAX_IMAGE_BYTES + 1)
    await file.close()
    if not data:
        raise HTTPException(status_code=400, detail="The uploaded file is empty.")
    if len(data) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=413, detail="Image exceeds the 8 MB limit.")

    try:
        image = Image.open(BytesIO(data))
        image_format = image.format
        if image.width * image.height > 40_000_000:
            raise HTTPException(status_code=413, detail="Image dimensions are too large.")
        image.verify()
    except (UnidentifiedImageError, OSError, Image.DecompressionBombError):
        raise HTTPException(status_code=415, detail="Upload a valid JPEG, PNG, or WEBP image.")

    if image_format not in ALLOWED_IMAGE_FORMATS:
        raise HTTPException(status_code=415, detail="Only JPEG, PNG, and WEBP images are supported.")

    try:
        contact_findings = await run_in_threadpool(scan_image_for_contact_data, data)
    except RuntimeError:
        raise HTTPException(
            status_code=503,
            detail="Image safety scanning is temporarily unavailable. Please try again later.",
        )
    if contact_findings:
        storage_name = f"{uuid.uuid4().hex}{ALLOWED_IMAGE_FORMATS[image_format][1]}"
        try:
            storage = get_media_storage()
            await run_in_threadpool(storage.save, storage_name, data, ALLOWED_IMAGE_FORMATS[image_format][0], True)
        except MediaStorageError:
            raise HTTPException(status_code=503, detail="Persistent private media storage is not configured.")
        try:
            review = PortfolioImageReview(
                owner_user_id=user.id,
                storage_name=storage_name,
                mime_type=ALLOWED_IMAGE_FORMATS[image_format][0],
                detected_categories=",".join(contact_findings),
                status="pending",
            )
            db.add(review)
            db.commit()
            db.refresh(review)
        except Exception:
            db.rollback()
            try:
                await run_in_threadpool(storage.delete, storage_name, True)
            except MediaStorageError:
                pass
            raise
        return JSONResponse(
            status_code=status.HTTP_202_ACCEPTED,
            content={
                "status": "pending_review",
                "review_id": review.id,
                "detected_categories": contact_findings,
                "message": "Image private review mein bhej di gayi hai. Approval se pehle portfolio mein visible nahi hogi.",
            },
        )

    mime_type, extension = ALLOWED_IMAGE_FORMATS[image_format]
    storage_name = f"{uuid.uuid4().hex}{extension}"
    try:
        storage = get_media_storage()
        await run_in_threadpool(storage.save, storage_name, data, mime_type)
    except MediaStorageError:
        raise HTTPException(status_code=503, detail="Persistent private media storage is not configured.")
    try:
        record = UploadedMedia(
            owner_user_id=user.id,
            storage_name=storage_name,
            mime_type=mime_type,
        )
        db.add(record)
        db.commit()
        db.refresh(record)
    except Exception:
        db.rollback()
        try:
            await run_in_threadpool(storage.delete, storage_name)
        except MediaStorageError:
            pass
        raise

    media_url = str(request.base_url).rstrip("/") + f"/api/v1/portfolio/uploads/{record.id}"
    return UploadResponse(
        upload_id=record.id,
        media_url=media_url,
        mime_type=mime_type,
        max_size_bytes=MAX_IMAGE_BYTES,
    )


@router.post("/upload-video", response_model=UploadResponse, status_code=status.HTTP_201_CREATED)
async def upload_portfolio_video(
    request: Request,
    file: UploadFile = File(...),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Store a bounded, signature-checked video privately for an artist."""
    require_artist(user)
    max_bytes = MAX_VIDEO_BYTES
    data = await file.read(max_bytes + 1)
    await file.close()
    if not data:
        raise HTTPException(status_code=400, detail="The uploaded video is empty.")
    if len(data) > max_bytes:
        raise HTTPException(status_code=413, detail="Video exceeds the 100 MB limit.")

    declared_type = (file.content_type or "").lower().split(";", 1)[0].strip()
    signatures = {
        "video/mp4": (".mp4", lambda value: len(value) >= 12 and value[4:8] == b"ftyp"),
        "video/quicktime": (".mov", lambda value: len(value) >= 12 and value[4:8] == b"ftyp"),
        "video/webm": (".webm", lambda value: value.startswith(bytes.fromhex("1A45DFA3"))),
    }
    spec = signatures.get(declared_type)
    if spec is None or not spec[1](data):
        raise HTTPException(
            status_code=415,
            detail="Upload a valid MP4, MOV, or WebM video.",
        )

    mime_type, extension = declared_type, spec[0]
    storage_name = f"{uuid.uuid4().hex}{extension}"
    try:
        storage = get_media_storage()
        await run_in_threadpool(storage.save, storage_name, data, mime_type)
    except MediaStorageError:
        raise HTTPException(status_code=503, detail="Persistent private media storage is not configured.")

    try:
        record = UploadedMedia(
            owner_user_id=user.id,
            storage_name=storage_name,
            mime_type=mime_type,
        )
        db.add(record)
        db.commit()
        db.refresh(record)
    except Exception:
        db.rollback()
        try:
            await run_in_threadpool(storage.delete, storage_name)
        except MediaStorageError:
            pass
        raise

    media_url = str(request.base_url).rstrip("/") + f"/api/v1/portfolio/uploads/{record.id}"
    return UploadResponse(
        upload_id=record.id,
        media_url=media_url,
        mime_type=mime_type,
        max_size_bytes=max_bytes,
    )


@router.get("/uploads/{upload_id}")
def get_private_upload(
    upload_id: int,
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    record = db.query(UploadedMedia).filter_by(id=upload_id).first()
    if record is None:
        raise HTTPException(status_code=404, detail="Image not found.")

    is_owner = record.owner_user_id == user.id
    public_profile_photo = (
        user.role in {"artist", "hirer"}
        and db.query(UserProfilePhoto.id)
        .join(User, User.id == UserProfilePhoto.user_id)
        .outerjoin(
            ArtistProfileVisibility,
            ArtistProfileVisibility.artist_user_id == User.id,
        )
        .filter(
            UserProfilePhoto.uploaded_media_id == upload_id,
            User.role == "artist",
            User.is_active.is_(True),
            (ArtistProfileVisibility.id.is_(None)) | (ArtistProfileVisibility.is_public.is_(True)),
        )
        .first() is not None
    )
    is_public_to_hirer = (
        user.role == "hirer"
        and db.query(PortfolioItem.id)
        .join(User, User.id == PortfolioItem.artist_user_id)
        .outerjoin(
            ArtistProfileVisibility,
            ArtistProfileVisibility.artist_user_id == User.id,
        )
        .filter(
            PortfolioItem.artist_user_id == record.owner_user_id,
            PortfolioItem.is_public.is_(True),
            User.role == "artist",
            User.is_active.is_(True),
            (ArtistProfileVisibility.id.is_(None)) | (ArtistProfileVisibility.is_public.is_(True)),
            PortfolioItem.media_url.like(
                f"%/api/v1/portfolio/uploads/{upload_id}"
            ),
        ).first() is not None
    )
    try:
        get_admin_user(user)
        is_admin = True
    except HTTPException as exc:
        if exc.status_code != 403:
            raise
        is_admin = False

    pending_verification_media = (
        is_admin
        and db.query(PhotoVerification.id).filter(
            PhotoVerification.status == "pending",
            or_(
                PhotoVerification.profile_photo_url.like(
                    f"%/api/v1/portfolio/uploads/{upload_id}"
                ),
                PhotoVerification.selfie_url.like(
                    f"%/api/v1/portfolio/uploads/{upload_id}"
                ),
            ),
        ).first() is not None
    )
    if not (
        is_owner
        or public_profile_photo
        or is_public_to_hirer
        or pending_verification_media
    ):
        raise HTTPException(status_code=404, detail="Image not found.")
    try:
        storage = get_media_storage()
        media_size = storage.size(record.storage_name)
        range_header = request.headers.get("range")
        headers = {
            "Cache-Control": "private, no-store",
            "X-Content-Type-Options": "nosniff",
            "Accept-Ranges": "bytes",
        }
        if range_header:
            import re
            match = re.fullmatch(r"bytes=(\d*)-(\d*)", range_header.strip())
            if not match or (not match.group(1) and not match.group(2)):
                raise HTTPException(status_code=416, detail="Invalid byte range.")
            if match.group(1):
                start = int(match.group(1))
                end = int(match.group(2)) if match.group(2) else media_size - 1
            else:
                suffix_length = int(match.group(2))
                start = max(0, media_size - suffix_length)
                end = media_size - 1
            if start >= media_size or end < start:
                raise HTTPException(
                    status_code=416,
                    detail="Requested byte range is not satisfiable.",
                    headers={"Content-Range": f"bytes */{media_size}"},
                )
            end = min(end, media_size - 1)
            media_data = storage.read_range(record.storage_name, start, end)
            headers["Content-Range"] = f"bytes {start}-{end}/{media_size}"
            headers["Content-Length"] = str(len(media_data))
            return Response(
                content=media_data,
                status_code=206,
                media_type=record.mime_type,
                headers=headers,
            )
        media_data = storage.read(record.storage_name)
        headers["Content-Length"] = str(len(media_data))
    except FileNotFoundError:
        raise HTTPException(status_code=404, detail="Media file is unavailable.")
    except MediaStorageError:
        raise HTTPException(status_code=503, detail="Private media storage is temporarily unavailable.")
    except ValueError:
        raise HTTPException(status_code=404, detail="Media file is unavailable.")
    return Response(content=media_data, media_type=record.mime_type, headers=headers)



@router.get("/public")
def list_public_portfolio(
    q: str | None = None,
    category: str | None = None,
    city: str | None = None,
    offset: int = 0,
    limit: int = 50,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Search public artist portfolio entries; only authenticated hirers may access."""
    require_hirer(user)
    query = (
        db.query(PortfolioItem, User, ArtistProfile, ArtistProfileDetails, ArtistProfileBio)
        .join(User, PortfolioItem.artist_user_id == User.id)
        .outerjoin(ArtistProfile, ArtistProfile.user_id == User.id)
        .outerjoin(ArtistProfileDetails, ArtistProfileDetails.artist_user_id == User.id)
        .outerjoin(ArtistProfileBio, ArtistProfileBio.artist_user_id == User.id)
        .outerjoin(ArtistProfileVisibility, ArtistProfileVisibility.artist_user_id == User.id)
        .filter(
            PortfolioItem.is_public.is_(True),
            User.is_active.is_(True),
            (ArtistProfileVisibility.id.is_(None)) | (ArtistProfileVisibility.is_public.is_(True)),
        )
    )
    if q and q.strip():
        term = "%" + q.strip()[:100] + "%"
        query = query.filter(User.full_name.ilike(term))
    if category and category.strip():
        query = query.filter(ArtistProfile.category.ilike("%" + category.strip()[:80] + "%"))
    if city and city.strip():
        query = query.filter(ArtistProfile.city.ilike("%" + city.strip()[:100] + "%"))
    rows = (
        query.order_by(PortfolioItem.id.desc())
        .offset(max(0, offset))
        .limit(min(max(limit, 1), 100))
        .all()
    )
    return [
        {
            "id": item.id,
            "title": item.title,
            "media_type": item.media_type,
            "media_url": item.media_url,
            "description": item.description,
            "is_public": item.is_public,
            "artist_user_id": artist.id,
            "artist_name": artist.full_name,
            "category": profile.category if profile else None,
            "city": profile.city if profile else None,
            "experience_years": details.experience_years if details else 0,
            "skills": details.skills if details else None,
            "bio": bio.bio if bio else None,
            "languages": bio.languages if bio else None,
        }
        for item, artist, profile, details, bio in rows
    ]


@router.get("/public/artists/{artist_user_id}")
def get_public_artist_profile(
    artist_user_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Return an artist profile only when the artist has at least one public portfolio item."""
    require_hirer(user)
    artist = db.query(User).filter(
        User.id == artist_user_id,
        User.role == "artist",
        User.is_active.is_(True),
    ).first()
    if artist is None:
        raise HTTPException(status_code=404, detail="Public artist profile not found.")

    visibility = db.query(ArtistProfileVisibility).filter_by(artist_user_id=artist.id).first()
    if visibility is not None and not visibility.is_public:
        raise HTTPException(status_code=404, detail="Public artist profile not found.")

    profile = db.query(ArtistProfile).filter_by(user_id=artist.id).first()
    profile_photo = db.query(UserProfilePhoto).filter_by(user_id=artist.id).first()
    verification = db.query(PhotoVerification).filter_by(user_id=artist.id).first()
    details = db.query(ArtistProfileDetails).filter_by(artist_user_id=artist.id).first()
    bio = db.query(ArtistProfileBio).filter_by(artist_user_id=artist.id).first()
    items = (
        db.query(PortfolioItem)
        .filter(
            PortfolioItem.artist_user_id == artist.id,
            PortfolioItem.is_public.is_(True),
        )
        .order_by(PortfolioItem.id.desc())
        .all()
    )
    if not items:
        raise HTTPException(status_code=404, detail="Public artist profile not found.")

    return {
        "artist_user_id": artist.id,
        "artist_name": artist.full_name,
        "is_verified": bool(verification and verification.status == "approved"),
        "profile_photo_url": (
            f"/api/v1/portfolio/uploads/{profile_photo.uploaded_media_id}"
            if profile_photo else None
        ),
        "category": profile.category if profile else None,
        "city": profile.city if profile else None,
        "experience_years": details.experience_years if details else 0,
        "skills": details.skills if details else None,
        "bio": bio.bio if bio else None,
        "languages": bio.languages if bio else None,
        "portfolio": [
            {
                "id": item.id,
                "title": item.title,
                "media_type": item.media_type,
                "media_url": item.media_url,
                "description": item.description,
            }
            for item in items
        ],
    }


@router.get("")
def list_my_portfolio(
    user: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    require_artist(user)
    items = db.query(PortfolioItem).filter_by(
        artist_user_id=user.id
    ).order_by(PortfolioItem.id.desc()).all()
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
    item = db.query(PortfolioItem).filter_by(id=item_id, artist_user_id=user.id).first()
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
    item = db.query(PortfolioItem).filter_by(id=item_id, artist_user_id=user.id).first()
    if item is None:
        raise HTTPException(status_code=404, detail="Portfolio item not found.")
    db.delete(item)
    db.commit()
