from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import Base, engine, get_db
from .models import ArtistProfile, HirerProfile, User
from .schemas import ArtistRegister, AuthResponse, HirerRegister, LoginRequest, UserResponse
from .security import create_access_token, hash_password, verify_password

router = APIRouter(prefix="/api/v1/auth", tags=["authentication"])


def _create_user(db: Session, *, full_name: str, email: str, password: str,
                 phone: str | None, role: str) -> User:
    normalized_email = email.strip().lower()
    existing = db.scalar(select(User).where(User.email == normalized_email))
    if existing:
        raise HTTPException(status_code=409, detail="An account with this email already exists.")

    user = User(
        full_name=full_name.strip(),
        email=normalized_email,
        phone=phone,
        password_hash=hash_password(password),
        role=role,
    )
    db.add(user)
    try:
        db.flush()
        return user
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="An account with this email already exists.")


@router.post("/register/artist", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
def register_artist(payload: ArtistRegister, db: Session = Depends(get_db)):
    user = _create_user(
        db, full_name=payload.full_name, email=str(payload.email),
        password=payload.password, phone=payload.phone, role="artist"
    )
    db.add(ArtistProfile(user_id=user.id, category=payload.category, city=payload.city))
    db.commit()
    db.refresh(user)
    token = create_access_token(str(user.id), user.role)
    return AuthResponse(access_token=token, user=UserResponse.model_validate(user))


@router.post("/register/hirer", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
def register_hirer(payload: HirerRegister, db: Session = Depends(get_db)):
    user = _create_user(
        db, full_name=payload.full_name, email=str(payload.email),
        password=payload.password, phone=payload.phone, role="hirer"
    )
    db.add(HirerProfile(
        user_id=user.id,
        organization_name=payload.organization_name,
        organization_type=payload.organization_type,
    ))
    db.commit()
    db.refresh(user)
    token = create_access_token(str(user.id), user.role)
    return AuthResponse(access_token=token, user=UserResponse.model_validate(user))


@router.post("/login", response_model=AuthResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    normalized_email = str(payload.email).strip().lower()
    user = db.scalar(select(User).where(User.email == normalized_email))
    if not user or not verify_password(payload.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Invalid email or password.")
    if not user.is_active:
        raise HTTPException(status_code=403, detail="This account is inactive.")

    token = create_access_token(str(user.id), user.role)
    return AuthResponse(access_token=token, user=UserResponse.model_validate(user))
