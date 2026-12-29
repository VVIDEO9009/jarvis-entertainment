from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import (
    ArtistProfile, ArtistProfileVisibility, CastingApplication, CastingProject, User,
)


def test_ai_recommendations_exclude_projects_artist_already_applied_to():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    hirer = User(
        full_name="Recommendation Hirer",
        email="recommendation-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    artist = User(
        full_name="Recommendation Artist",
        email="recommendation-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([hirer, artist])
    db.commit()
    db.refresh(hirer)
    db.refresh(artist)

    applied_project = CastingProject(
        hirer_user_id=hirer.id,
        title="Already applied role",
        category="Actor",
        description="A role the artist has already applied for.",
        city="Ayodhya",
        status="open",
    )
    recommended_project = CastingProject(
        hirer_user_id=hirer.id,
        title="New opportunity",
        category="Actor",
        description="A new role for an actor.",
        city="Lucknow",
        status="open",
    )
    db.add_all([applied_project, recommended_project])
    db.commit()
    db.refresh(applied_project)
    db.refresh(recommended_project)
    db.add(CastingApplication(
        project_id=applied_project.id,
        artist_user_id=artist.id,
        message="I would like to audition for this role.",
        status="submitted",
    ))
    db.commit()

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: artist
    try:
        with TestClient(app) as client:
            response = client.get("/api/v1/ai/recommendations")
            assert response.status_code == 200
            recommendations = response.json()["recommendations"]
            recommended_ids = [item["project"]["id"] for item in recommendations]
            assert recommended_ids == [recommended_project.id]
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)



def test_hirer_discovery_returns_only_public_unapplied_artist_profiles():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    hirer = User(
        full_name="Discovery Hirer",
        email="discovery-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    public_artist = User(
        full_name="Public Artist",
        email="public-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    private_artist = User(
        full_name="Private Artist",
        email="private-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([hirer, public_artist, private_artist])
    db.commit()
    db.refresh(hirer)
    db.refresh(public_artist)
    db.refresh(private_artist)
    project = CastingProject(
        hirer_user_id=hirer.id,
        title="Hindi theatre actor",
        category="Actor",
        description="Seeking an actor who can perform Hindi theatre.",
        city="Lucknow",
        status="open",
    )
    db.add_all([
        project,
        ArtistProfile(user_id=public_artist.id, category="Actor", city="Lucknow"),
        ArtistProfile(user_id=private_artist.id, category="Actor", city="Lucknow"),
        ArtistProfileVisibility(artist_user_id=private_artist.id, is_public=False),
    ])
    db.commit()
    db.refresh(project)

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: hirer
    try:
        with TestClient(app) as client:
            response = client.get(
                f"/api/v1/ai/projects/{project.id}/discover-matches"
            )
        assert response.status_code == 200
        matches = response.json()["matches"]
        assert [item["artist_user_id"] for item in matches] == [public_artist.id]
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
