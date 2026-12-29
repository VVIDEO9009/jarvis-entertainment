import os

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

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
from .routes_admin import router as admin_router
from .routes_ai import router as ai_router
from .routes_wallet import router as wallet_router
from .routes_image_reviews import admin_router as admin_image_reviews_router
from .routes_image_reviews import portfolio_router as portfolio_image_reviews_router

@asynccontextmanager
async def lifespan(app: FastAPI):
    # Never mutate a production schema implicitly during application startup.
    # Production schema changes must be reviewed and applied through Alembic.
    app_env = os.getenv("APP_ENV", "development").strip().lower()
    if app_env in {"development", "dev", "test"}:
        Base.metadata.create_all(bind=engine)
    elif app_env not in {"production", "prod"}:
        raise RuntimeError(
            "APP_ENV must be one of: development, dev, test, production, prod."
        )
    yield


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
    return {
        "status": "ok",
        "service": "jarvis-entertainment-api",
    }
