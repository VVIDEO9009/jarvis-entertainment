import asyncio
import logging
import os
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from . import models  # noqa: F401 - registers SQLAlchemy models
from .database import Base, engine
from .routes_auth import router as auth_router
from .routes_profiles import router as profiles_router
from .routes_artist_details import router as artist_details_router
from .routes_artist_visibility import router as artist_visibility_router
from .routes_artist_social import router as artist_social_router
from .routes_availability import router as availability_router
from .routes_photo_verification import router as photo_verification_router
from .routes_portfolio import router as portfolio_router
from .routes_casting_projects import router as casting_projects_router
from .routes_casting_reviews import router as casting_reviews_router
from .routes_messages import router as messages_router
from .routes_notifications import router as notifications_router
from .routes_push import router as push_router
from .routes_trust_safety import router as trust_safety_router
from .routes_wallet import router as wallet_router
from .routes_admin import router as admin_router
from .routes_ai import router as ai_router
from .routes_image_reviews import admin_router as admin_image_reviews_router
from .routes_image_reviews import portfolio_router as portfolio_image_reviews_router


def _auto_create_tables_enabled() -> bool:
    """Allow create_all only when an operator explicitly enables local bootstrap."""
    return os.getenv("AUTO_CREATE_TABLES", "false").strip().lower() in {
        "1", "true", "yes", "on",
    }


def _bounded_int_env(name: str, default: int, *, minimum: int, maximum: int) -> int:
    """Read a bounded integer setting; invalid values safely fall back to default."""
    try:
        value = int(os.getenv(name, str(default)).strip())
    except (TypeError, ValueError):
        value = default
    return max(minimum, min(value, maximum))


def _push_worker_settings() -> tuple[int, int]:
    """Use the same poll and batch settings as the standalone push worker."""
    poll_seconds = _bounded_int_env(
        "PUSH_WORKER_POLL_SECONDS", 5, minimum=1, maximum=300
    )
    batch_size = _bounded_int_env(
        "PUSH_WORKER_BATCH_SIZE", 25, minimum=1, maximum=100
    )
    return poll_seconds, batch_size


logger = logging.getLogger(__name__)


async def _run_push_outbox_worker() -> None:
    """Poll the durable outbox without blocking FastAPI's event loop."""
    from .push_delivery import process_outbox_batch

    poll_seconds, batch_size = _push_worker_settings()
    while True:
        try:
            counts = await asyncio.to_thread(process_outbox_batch, batch_size)
            if any(counts.values()):
                logger.info("Push outbox batch completed: %s", counts)
        except Exception:
            logger.exception("Push outbox worker iteration failed")
        await asyncio.sleep(poll_seconds)


@asynccontextmanager
async def lifespan(_app: FastAPI):
    # Production schema changes must be applied with Alembic before deployment.
    # create_all is a local bootstrap convenience and is disabled by default.
    if _auto_create_tables_enabled():
        Base.metadata.create_all(bind=engine)
    worker_enabled = os.getenv("PUSH_WORKER_ENABLED", "true").strip().lower() in {
        "1", "true", "yes", "on",
    }
    worker_task = asyncio.create_task(_run_push_outbox_worker()) if worker_enabled else None
    try:
        yield
    finally:
        if worker_task is not None:
            worker_task.cancel()
            try:
                await worker_task
            except asyncio.CancelledError:
                pass


app = FastAPI(
    title="JARVIS ENTERTAINMENT API",
    description="API for the JARVIS ENTERTAINMENT artist and casting marketplace.",
    version="0.3.0",
    lifespan=lifespan,
)

# Configure exact browser origins through CORS_ALLOW_ORIGINS (comma-separated).
# The localhost defaults are for local development only; production deployments
# must set this variable to the real web-client origins.
_cors_origins = [
    origin.strip().rstrip("/")
    for origin in os.getenv(
        "CORS_ALLOW_ORIGINS",
        "http://localhost:3000,http://127.0.0.1:3000",
    ).split(",")
    if origin.strip()
]
app.add_middleware(
    CORSMiddleware,
    allow_origins=_cors_origins,
    allow_credentials=False,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)

app.include_router(auth_router)
app.include_router(profiles_router)
app.include_router(artist_details_router)
app.include_router(artist_visibility_router)
app.include_router(artist_social_router)
app.include_router(availability_router)
app.include_router(photo_verification_router)
app.include_router(portfolio_router)
app.include_router(casting_projects_router)
app.include_router(casting_reviews_router)
app.include_router(messages_router)
app.include_router(notifications_router)
app.include_router(push_router)
app.include_router(admin_router)
app.include_router(ai_router)
app.include_router(trust_safety_router)
app.include_router(wallet_router)
app.include_router(portfolio_image_reviews_router)
app.include_router(admin_image_reviews_router)


@app.get("/")
async def root():
    return {
        "app": "JARVIS ENTERTAINMENT",
        "status": "running",
        "version": "0.3.0",
    }


@app.get("/api/v1/health")
async def health():
    """Readiness check: confirm the API process and database are both usable."""
    try:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))
    except SQLAlchemyError:
        from fastapi import HTTPException
        raise HTTPException(status_code=503, detail="Database is unavailable.")
    return {
        "status": "ok",
        "service": "jarvis-entertainment-api",
        "database": "connected",
    }
