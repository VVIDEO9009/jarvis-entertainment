import httpx
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import ai_provider
from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import ArtistProfile, CastingApplication, CastingProject, User


def test_external_provider_failure_keeps_local_artist_and_hirer_matches(monkeypatch):
    monkeypatch.setenv("AI_API_KEY", "test-only-secret")
    monkeypatch.setenv("AI_MODEL", "test-only-model")
    monkeypatch.delenv("AI_API_BASE_URL", raising=False)

    def fail_provider(*args, **kwargs):
        raise httpx.ConnectError("simulated private provider outage")

    monkeypatch.setattr(ai_provider.httpx, "post", fail_provider)

    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    Base.metadata.create_all(bind=engine)
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    db = TestingSession()

    hirer = User(
        full_name="Test Hirer",
        email="hirer@example.test",
        password_hash="not-a-real-password-hash",
        role="hirer",
        is_active=True,
        email_verified=True,
    )
    artist = User(
        full_name="Test Artist",
        email="artist@example.test",
        password_hash="not-a-real-password-hash",
        role="artist",
        is_active=True,
        email_verified=True,
    )
    db.add_all([hirer, artist])
    db.flush()
    project = CastingProject(
        hirer_user_id=hirer.id,
        title="Short film actor",
        category="Actor",
        description="A short scripted performance.",
        city="Ayodhya",
        status="open",
    )
    db.add(project)
    db.flush()
    db.add_all([
        ArtistProfile(user_id=artist.id, category="Actor", city="Ayodhya"),
        CastingApplication(
            project_id=project.id,
            artist_user_id=artist.id,
            message="I would like to audition.",
            status="submitted",
        ),
    ])
    db.commit()

    current_user = {"value": hirer}

    def override_db():
        yield db

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: current_user["value"]
    client = TestClient(app)
    try:
        hirer_response = client.get(
            f"/api/v1/ai/projects/{project.id}/matches?use_external_ai=true"
        )
        assert hirer_response.status_code == 200
        hirer_payload = hirer_response.json()
        assert hirer_payload["engine"] == "jarvis-local-match-v1"
        assert hirer_payload["provider_enhanced"] is False
        assert len(hirer_payload["matches"]) == 1
        assert hirer_payload["matches"][0]["artist_user_id"] == artist.id
        assert hirer_payload["matches"][0]["match_score"] == 80

        current_user["value"] = artist
        artist_response = client.get(
            "/api/v1/ai/recommendations?use_external_ai=true"
        )
        assert artist_response.status_code == 200
        artist_payload = artist_response.json()
        assert artist_payload["engine"] == "jarvis-local-match-v1"
        assert artist_payload["provider_enhanced"] is False
        assert len(artist_payload["recommendations"]) == 1
        assert artist_payload["recommendations"][0]["project"]["id"] == project.id
        assert artist_payload["recommendations"][0]["match_score"] == 80
    finally:
        app.dependency_overrides.pop(get_db, None)
        app.dependency_overrides.pop(get_current_user, None)
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
