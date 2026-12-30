import hashlib
import hmac
import os
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import delete, select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import get_db
from .models import ArtistProfile, AuthLoginAttempt, HirerProfile, User
from .schemas import ArtistRegister, AuthResponse, HirerRegister, LoginRequest, UserResponse
from .security import JWT_SECRET, create_access_token, hash_password, verify_password

router = APIRouter(prefix="/api/v1/auth", tags=["authentication"])

LOGIN_ACCOUNT_FAILURE_LIMIT = int(os.getenv("LOGIN_ACCOUNT_FAILURE_LIMIT", "5"))
LOGIN_IP_FAILURE_LIMIT = int(os.getenv("LOGIN_IP_FAILURE_LIMIT", "30"))
LOGIN_FAILURE_WINDOW_SECONDS = int(os.getenv("LOGIN_FAILURE_WINDOW_SECONDS", "900"))
LOGIN_LOCKOUT_SECONDS = int(os.getenv("LOGIN_LOCKOUT_SECONDS", "900"))


def _login_bucket_key(scope: str, identity: str) -> str:
    if not JWT_SECRET:
        raise RuntimeError("JWT_SECRET must be configured before login throttling.")
    value = f"{scope}|{identity.strip().lower()}"
    digest = hmac.new(JWT_SECRET.encode("utf-8"), value.encode("utf-8"), hashlib.sha256).hexdigest()
    return digest


def _aware_utc(value: datetime) -> datetime:
    # SQLite returns naive datetimes even when timezone=True; PostgreSQL returns aware.
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value.astimezone(timezone.utc)


def _locked_login_buckets(db: Session, bucket_keys: list[str], now: datetime) -> dict[str, AuthLoginAttempt]:
    # Expire old buckets so random/unknown login identifiers cannot grow this
    # table indefinitely. The retention window is bounded by the throttle window.
    db.execute(delete(AuthLoginAttempt).where(
        AuthLoginAttempt.window_started_at < now - timedelta(seconds=LOGIN_FAILURE_WINDOW_SECONDS)
    ))
    table = AuthLoginAttempt.__table__
    values = [
        {
            "bucket_key": key,
            "window_started_at": now,
            "failed_attempts": 0,
            "blocked_until": None,
        }
        for key in sorted(set(bucket_keys))
    ]
    dialect = db.get_bind().dialect.name
    if dialect == "postgresql":
        statement = pg_insert(table).values(values).on_conflict_do_nothing(index_elements=["bucket_key"])
    elif dialect == "sqlite":
        statement = sqlite_insert(table).values(values).on_conflict_do_nothing(index_elements=["bucket_key"])
    else:
        raise RuntimeError("Login throttling requires PostgreSQL or SQLite.")
    db.execute(statement)
    # Consistent key ordering prevents account/IP lock-order deadlocks.
    rows = db.execute(
        select(AuthLoginAttempt)
        .where(AuthLoginAttempt.bucket_key.in_(sorted(set(bucket_keys))))
        .order_by(AuthLoginAttempt.bucket_key)
        .with_for_update()
    ).scalars().all()
    return {row.bucket_key: row for row in rows}


def _record_login_failure(db: Session, bucket: AuthLoginAttempt, now: datetime, limit: int) -> bool:
    window_start = _aware_utc(bucket.window_started_at)
    if (now - window_start).total_seconds() >= LOGIN_FAILURE_WINDOW_SECONDS:
        bucket.window_started_at = now
        bucket.failed_attempts = 0
        bucket.blocked_until = None
    bucket.failed_attempts += 1
    locked = bucket.failed_attempts >= limit
    if locked:
        bucket.blocked_until = now + timedelta(seconds=LOGIN_LOCKOUT_SECONDS)
    return locked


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
def login(payload: LoginRequest, request: Request, db: Session = Depends(get_db)):
    normalized_email = str(payload.email).strip().lower()
    # Use the socket peer only. If deployed behind a reverse proxy, configure Uvicorn's
    # --proxy-headers with an explicit --forwarded-allow-ips list; never trust
    # arbitrary X-Forwarded-For values from clients.
    client_ip = request.client.host if request.client else "unknown"
    now = datetime.now(timezone.utc)
    user = db.scalar(select(User).where(User.email == normalized_email))

    # Known accounts receive an account-wide bucket as well as an IP bucket,
    # preventing IP rotation from bypassing the account limit. Unknown emails
    # only consume the IP bucket, avoiding unbounded rows for arbitrary emails.
    account_key = _login_bucket_key("account", normalized_email) if user else None
    ip_key = _login_bucket_key("ip", client_ip)
    bucket_keys = [key for key in (account_key, ip_key) if key is not None]
    buckets = _locked_login_buckets(db, bucket_keys, now)
    limits = {
        ip_key: LOGIN_IP_FAILURE_LIMIT,
        **({account_key: LOGIN_ACCOUNT_FAILURE_LIMIT} if account_key else {}),
    }

    for key, bucket in buckets.items():
        if bucket.blocked_until is not None and _aware_utc(bucket.blocked_until) > now:
            retry_after = max(1, int((_aware_utc(bucket.blocked_until) - now).total_seconds()))
            db.rollback()
            raise HTTPException(
                status_code=429,
                detail="Too many failed login attempts. Try again later.",
                headers={"Retry-After": str(retry_after)},
            )

    valid_password = bool(user and verify_password(payload.password, user.password_hash))
    if not valid_password:
        locked = False
        for key, bucket in buckets.items():
            if bucket.blocked_until is not None and _aware_utc(bucket.blocked_until) <= now:
                bucket.failed_attempts = 0
                bucket.blocked_until = None
                bucket.window_started_at = now
            locked = _record_login_failure(db, bucket, now, limits[key]) or locked
        db.commit()
        if locked:
            raise HTTPException(
                status_code=429,
                detail="Too many failed login attempts. Try again later.",
                headers={"Retry-After": str(LOGIN_LOCKOUT_SECONDS)},
            )
        raise HTTPException(status_code=401, detail="Invalid email or password.")

    if not user.is_active:
        db.rollback()
        raise HTTPException(status_code=403, detail="This account is inactive.")

    # A successful authentication clears both counters for this request.
    db.execute(delete(AuthLoginAttempt).where(AuthLoginAttempt.bucket_key.in_(bucket_keys)))
    db.commit()
    token = create_access_token(str(user.id), user.role)
    return AuthResponse(access_token=token, user=UserResponse.model_validate(user))
