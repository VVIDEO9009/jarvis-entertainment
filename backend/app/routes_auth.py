import hashlib
import hmac
import os
import secrets
import smtplib
import ssl
from datetime import datetime, timedelta, timezone
from email.message import EmailMessage

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import delete, select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import get_db
from .models import (
    ArtistProfile, AuthLoginAttempt, EmailVerificationCode, HirerProfile,
    PasswordResetCode, User,
)
from .schemas import (
    ArtistRegister, AuthResponse, HirerRegister, LoginRequest,
    PasswordResetConfirm, PasswordResetRequest, RegistrationPendingResponse,
    ResendVerificationRequest, UserResponse, VerifyEmailRequest,
)
from .security import JWT_SECRET, create_access_token, hash_password, verify_password

router = APIRouter(prefix="/api/v1/auth", tags=["authentication"])

LOGIN_ACCOUNT_FAILURE_LIMIT = int(os.getenv("LOGIN_ACCOUNT_FAILURE_LIMIT", "5"))
LOGIN_IP_FAILURE_LIMIT = int(os.getenv("LOGIN_IP_FAILURE_LIMIT", "30"))
LOGIN_FAILURE_WINDOW_SECONDS = int(os.getenv("LOGIN_FAILURE_WINDOW_SECONDS", "900"))
LOGIN_LOCKOUT_SECONDS = int(os.getenv("LOGIN_LOCKOUT_SECONDS", "900"))
EMAIL_OTP_TTL_SECONDS = int(os.getenv("EMAIL_OTP_TTL_SECONDS", "600"))
EMAIL_OTP_RESEND_COOLDOWN_SECONDS = int(os.getenv("EMAIL_OTP_RESEND_COOLDOWN_SECONDS", "60"))
EMAIL_OTP_MAX_ATTEMPTS = int(os.getenv("EMAIL_OTP_MAX_ATTEMPTS", "5"))
EMAIL_OTP_IP_LIMIT = int(os.getenv("EMAIL_OTP_IP_LIMIT", "10"))
PASSWORD_RESET_TTL_SECONDS = int(os.getenv("PASSWORD_RESET_TTL_SECONDS", "900"))
PASSWORD_RESET_MAX_ATTEMPTS = int(os.getenv("PASSWORD_RESET_MAX_ATTEMPTS", "5"))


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


def _enforce_email_otp_ip_limit(request: Request, db: Session) -> None:
    client_ip = request.client.host if request.client else "unknown"
    now = datetime.now(timezone.utc)
    key = _login_bucket_key("email-otp-ip", client_ip)
    bucket = _locked_login_buckets(db, [key], now)[key]
    if bucket.blocked_until is not None and _aware_utc(bucket.blocked_until) > now:
        retry_after = max(1, int((_aware_utc(bucket.blocked_until) - now).total_seconds()))
        db.rollback()
        raise HTTPException(
            status_code=429,
            detail="Too many verification requests. Try again later.",
            headers={"Retry-After": str(retry_after)},
        )
    if bucket.blocked_until is not None:
        bucket.failed_attempts = 0
        bucket.blocked_until = None
        bucket.window_started_at = now
    if _record_login_failure(db, bucket, now, EMAIL_OTP_IP_LIMIT):
        db.commit()
        raise HTTPException(
            status_code=429,
            detail="Too many verification requests. Try again later.",
            headers={"Retry-After": str(LOGIN_LOCKOUT_SECONDS)},
        )
    db.commit()


def _otp_digest(user_id: int, code: str) -> str:
    if not JWT_SECRET:
        raise RuntimeError("JWT_SECRET must be configured before email verification.")
    value = f"email-verification|{user_id}|{code}"
    return hmac.new(JWT_SECRET.encode("utf-8"), value.encode("utf-8"), hashlib.sha256).hexdigest()


def _send_verification_email(email: str, code: str) -> None:
    host = os.getenv("SMTP_HOST")
    sender = os.getenv("SMTP_FROM_EMAIL")
    if not host or not sender:
        raise RuntimeError("SMTP_HOST and SMTP_FROM_EMAIL must be configured.")
    port = int(os.getenv("SMTP_PORT", "587"))
    username = os.getenv("SMTP_USERNAME")
    password = os.getenv("SMTP_PASSWORD")
    use_ssl = os.getenv("SMTP_USE_SSL", "false").lower() == "true"
    use_starttls = os.getenv("SMTP_STARTTLS", "true").lower() == "true"

    message = EmailMessage()
    message["Subject"] = "Verify your JARVIS ENTERTAINMENT email"
    message["From"] = sender
    message["To"] = email
    message.set_content(
        f"Your JARVIS ENTERTAINMENT verification code is {code}. "
        f"It expires in {EMAIL_OTP_TTL_SECONDS // 60} minutes. "
        "If you did not create this account, you can ignore this email."
    )

    if use_ssl:
        with smtplib.SMTP_SSL(host, port, timeout=15, context=ssl.create_default_context()) as server:
            if username:
                server.login(username, password or "")
            server.send_message(message)
    else:
        with smtplib.SMTP(host, port, timeout=15) as server:
            if use_starttls:
                server.starttls(context=ssl.create_default_context())
            if username:
                server.login(username, password or "")
            server.send_message(message)


def _store_verification_code(db: Session, user: User, now: datetime) -> tuple[str | None, int]:
    record = db.scalar(
        select(EmailVerificationCode)
        .where(EmailVerificationCode.user_id == user.id)
        .with_for_update()
    )
    if record is not None:
        elapsed = (now - _aware_utc(record.last_sent_at)).total_seconds()
        if elapsed < EMAIL_OTP_RESEND_COOLDOWN_SECONDS:
            return None, max(1, int(EMAIL_OTP_RESEND_COOLDOWN_SECONDS - elapsed))

    code = f"{secrets.randbelow(1_000_000):06d}"
    if record is None:
        record = EmailVerificationCode(
            user_id=user.id,
            code_hash=_otp_digest(user.id, code),
            expires_at=now + timedelta(seconds=EMAIL_OTP_TTL_SECONDS),
            attempts=0,
            last_sent_at=now,
        )
        db.add(record)
    else:
        record.code_hash = _otp_digest(user.id, code)
        record.expires_at = now + timedelta(seconds=EMAIL_OTP_TTL_SECONDS)
        record.attempts = 0
        record.last_sent_at = now
    return code, 0


def _deliver_verification_code(email: str, code: str) -> None:
    try:
        _send_verification_email(email, code)
    except Exception:
        # Never expose SMTP credentials or provider errors to the API caller.
        raise HTTPException(
            status_code=503,
            detail="Account created, but verification email could not be sent. Configure email delivery and request a new code.",
        )


def _password_reset_digest(user_id: int, code: str) -> str:
    if not JWT_SECRET:
        raise RuntimeError("JWT_SECRET must be configured before password reset.")
    value = f"password-reset|{user_id}|{code}"
    return hmac.new(JWT_SECRET.encode("utf-8"), value.encode("utf-8"), hashlib.sha256).hexdigest()


def _send_password_reset_email(email: str, code: str) -> None:
    host = os.getenv("SMTP_HOST")
    sender = os.getenv("SMTP_FROM_EMAIL")
    if not host or not sender:
        raise RuntimeError("SMTP_HOST and SMTP_FROM_EMAIL must be configured.")
    port = int(os.getenv("SMTP_PORT", "587"))
    username = os.getenv("SMTP_USERNAME")
    password = os.getenv("SMTP_PASSWORD")
    use_ssl = os.getenv("SMTP_USE_SSL", "false").lower() == "true"
    use_starttls = os.getenv("SMTP_STARTTLS", "true").lower() == "true"

    message = EmailMessage()
    message["Subject"] = "Reset your JARVIS ENTERTAINMENT password"
    message["From"] = sender
    message["To"] = email
    message.set_content(
        f"Your JARVIS ENTERTAINMENT password reset code is {code}. "
        f"It expires in {PASSWORD_RESET_TTL_SECONDS // 60} minutes. "
        "If you did not request a password reset, ignore this email."
    )

    if use_ssl:
        with smtplib.SMTP_SSL(host, port, timeout=15, context=ssl.create_default_context()) as server:
            if username:
                server.login(username, password or "")
            server.send_message(message)
    else:
        with smtplib.SMTP(host, port, timeout=15) as server:
            if use_starttls:
                server.starttls(context=ssl.create_default_context())
            if username:
                server.login(username, password or "")
            server.send_message(message)


def _store_password_reset_code(db: Session, user: User, now: datetime) -> tuple[str | None, int]:
    record = db.scalar(
        select(PasswordResetCode)
        .where(PasswordResetCode.user_id == user.id)
        .with_for_update()
    )
    if record is not None:
        elapsed = (now - _aware_utc(record.last_sent_at)).total_seconds()
        if elapsed < EMAIL_OTP_RESEND_COOLDOWN_SECONDS:
            return None, max(1, int(EMAIL_OTP_RESEND_COOLDOWN_SECONDS - elapsed))

    code = f"{secrets.randbelow(1_000_000):06d}"
    if record is None:
        record = PasswordResetCode(
            user_id=user.id,
            code_hash=_password_reset_digest(user.id, code),
            expires_at=now + timedelta(seconds=PASSWORD_RESET_TTL_SECONDS),
            attempts=0,
            last_sent_at=now,
        )
        db.add(record)
    else:
        record.code_hash = _password_reset_digest(user.id, code)
        record.expires_at = now + timedelta(seconds=PASSWORD_RESET_TTL_SECONDS)
        record.attempts = 0
        record.last_sent_at = now
    return code, 0


def _deliver_password_reset_code(email: str, code: str) -> None:
    try:
        _send_password_reset_email(email, code)
    except Exception:
        raise HTTPException(
            status_code=503,
            detail="Password reset email could not be sent. Please try again later.",
        )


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
        email_verified=False,
    )
    db.add(user)
    try:
        db.flush()
        return user
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="An account with this email already exists.")


@router.post("/register/artist", response_model=RegistrationPendingResponse, status_code=status.HTTP_201_CREATED)
def register_artist(payload: ArtistRegister, request: Request, db: Session = Depends(get_db)):
    _enforce_email_otp_ip_limit(request, db)
    user = _create_user(
        db, full_name=payload.full_name, email=str(payload.email),
        password=payload.password, phone=payload.phone, role="artist"
    )
    db.add(ArtistProfile(user_id=user.id, category=payload.category, city=payload.city))
    code, _ = _store_verification_code(db, user, datetime.now(timezone.utc))
    db.commit()
    _deliver_verification_code(user.email, code)
    return RegistrationPendingResponse(
        message="Verification code sent. Verify your email to activate your account.",
        email=user.email,
    )


@router.post("/register/hirer", response_model=RegistrationPendingResponse, status_code=status.HTTP_201_CREATED)
def register_hirer(payload: HirerRegister, request: Request, db: Session = Depends(get_db)):
    _enforce_email_otp_ip_limit(request, db)
    user = _create_user(
        db, full_name=payload.full_name, email=str(payload.email),
        password=payload.password, phone=payload.phone, role="hirer"
    )
    db.add(HirerProfile(
        user_id=user.id,
        organization_name=payload.organization_name,
        organization_type=payload.organization_type,
    ))
    code, _ = _store_verification_code(db, user, datetime.now(timezone.utc))
    db.commit()
    _deliver_verification_code(user.email, code)
    return RegistrationPendingResponse(
        message="Verification code sent. Verify your email to activate your account.",
        email=user.email,
    )


@router.post("/verify-email", response_model=AuthResponse)
def verify_email(payload: VerifyEmailRequest, request: Request, db: Session = Depends(get_db)):
    _enforce_email_otp_ip_limit(request, db)
    email = str(payload.email).strip().lower()
    user = db.scalar(select(User).where(User.email == email).with_for_update())
    if user is None or user.email_verified:
        raise HTTPException(status_code=400, detail="Invalid or expired verification code.")

    record = db.scalar(
        select(EmailVerificationCode)
        .where(EmailVerificationCode.user_id == user.id)
        .with_for_update()
    )
    now = datetime.now(timezone.utc)
    if record is None or _aware_utc(record.expires_at) <= now:
        if record is not None:
            db.delete(record)
            db.commit()
        raise HTTPException(status_code=400, detail="Invalid or expired verification code.")
    if record.attempts >= EMAIL_OTP_MAX_ATTEMPTS:
        db.rollback()
        raise HTTPException(status_code=429, detail="Too many incorrect codes. Request a new code.")

    record.attempts += 1
    expected = _otp_digest(user.id, payload.code)
    if not hmac.compare_digest(record.code_hash, expected):
        db.commit()
        raise HTTPException(status_code=400, detail="Invalid or expired verification code.")

    user.email_verified = True
    db.delete(record)
    db.commit()
    db.refresh(user)
    token = create_access_token(str(user.id), user.role, user.token_version)
    return AuthResponse(access_token=token, user=UserResponse.model_validate(user))


@router.post("/resend-verification")
def resend_verification(payload: ResendVerificationRequest, request: Request, db: Session = Depends(get_db)):
    _enforce_email_otp_ip_limit(request, db)
    email = str(payload.email).strip().lower()
    user = db.scalar(select(User).where(User.email == email).with_for_update())
    if user is None or user.email_verified:
        return {"message": "If the account needs verification, a code will be sent."}

    code, retry_after = _store_verification_code(db, user, datetime.now(timezone.utc))
    if code is None:
        db.rollback()
        return {"message": "If the account needs verification, a code will be sent."}
    db.commit()
    _deliver_verification_code(user.email, code)
    return {"message": "If the account needs verification, a code will be sent."}




@router.post("/request-password-reset")
def request_password_reset(
    payload: PasswordResetRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    _enforce_email_otp_ip_limit(request, db)
    email = str(payload.email).strip().lower()
    user = db.scalar(select(User).where(User.email == email).with_for_update())
    if user is None or not user.is_active or not user.email_verified:
        return {"message": "If the account is eligible, a password reset code will be sent."}

    code, _ = _store_password_reset_code(db, user, datetime.now(timezone.utc))
    if code is None:
        db.rollback()
        return {"message": "If the account is eligible, a password reset code will be sent."}
    db.commit()
    _deliver_password_reset_code(user.email, code)
    return {"message": "If the account is eligible, a password reset code will be sent."}


@router.post("/reset-password")
def reset_password(
    payload: PasswordResetConfirm,
    request: Request,
    db: Session = Depends(get_db),
):
    _enforce_email_otp_ip_limit(request, db)
    email = str(payload.email).strip().lower()
    user = db.scalar(select(User).where(User.email == email).with_for_update())
    if user is None or not user.is_active or not user.email_verified:
        raise HTTPException(status_code=400, detail="Invalid or expired password reset code.")

    record = db.scalar(
        select(PasswordResetCode)
        .where(PasswordResetCode.user_id == user.id)
        .with_for_update()
    )
    now = datetime.now(timezone.utc)
    if record is None or _aware_utc(record.expires_at) <= now:
        if record is not None:
            db.delete(record)
            db.commit()
        raise HTTPException(status_code=400, detail="Invalid or expired password reset code.")
    if record.attempts >= PASSWORD_RESET_MAX_ATTEMPTS:
        db.rollback()
        raise HTTPException(status_code=429, detail="Too many incorrect codes. Request a new reset code.")

    record.attempts += 1
    expected = _password_reset_digest(user.id, payload.code)
    if not hmac.compare_digest(record.code_hash, expected):
        db.commit()
        raise HTTPException(status_code=400, detail="Invalid or expired password reset code.")

    user.password_hash = hash_password(payload.new_password)
    user.token_version += 1
    db.delete(record)
    db.commit()
    return {"message": "Password reset successful. Please log in again."}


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
    if not user.email_verified:
        db.rollback()
        raise HTTPException(status_code=403, detail="Please verify your email before logging in.")

    # A successful authentication clears both counters for this request.
    db.execute(delete(AuthLoginAttempt).where(AuthLoginAttempt.bucket_key.in_(bucket_keys)))
    db.commit()
    token = create_access_token(str(user.id), user.role, user.token_version)
    return AuthResponse(access_token=token, user=UserResponse.model_validate(user))
