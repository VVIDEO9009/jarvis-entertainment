from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import CastingApplication, CastingProject, User


def test_hirer_application_status_transitions_are_enforced():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    hirer = User(
        full_name="Lifecycle Hirer",
        email="lifecycle-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    artist = User(
        full_name="Lifecycle Artist",
        email="lifecycle-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([hirer, artist])
    db.commit()
    db.refresh(hirer)
    db.refresh(artist)
    project = CastingProject(
        hirer_user_id=hirer.id,
        title="Lifecycle Film Casting",
        category="Actor",
        description="Seeking an actor for a feature film role.",
        city="Ayodhya",
        status="open",
    )
    db.add(project)
    db.commit()
    db.refresh(project)
    application = CastingApplication(
        project_id=project.id,
        artist_user_id=artist.id,
        message="I would like to audition for this role.",
        status="submitted",
    )
    db.add(application)
    db.commit()
    db.refresh(application)

    def override_db():
        session = TestingSession()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: hirer
    try:
        with TestClient(app) as client:
            base = f"/api/v1/casting-projects/{project.id}/applications/{application.id}"
            shortlisted = client.patch(base, json={"status": "shortlisted"})
            assert shortlisted.status_code == 200
            assert shortlisted.json()["status"] == "shortlisted"

            # Repeating the current status is safe and idempotent.
            repeated = client.patch(base, json={"status": "shortlisted"})
            assert repeated.status_code == 200
            assert repeated.json()["status"] == "shortlisted"

            rejected = client.patch(base, json={"status": "rejected"})
            assert rejected.status_code == 200
            assert rejected.json()["status"] == "rejected"

            # Rejected is a final state and cannot be changed to selected.
            locked = client.patch(base, json={"status": "selected"})
            assert locked.status_code == 409
            assert locked.json()["detail"]

            # Withdrawn applications cannot be changed by a hirer.
            session = TestingSession()
            row = session.query(CastingApplication).filter_by(id=application.id).first()
            row.status = "withdrawn"
            session.commit()
            session.close()
            withdrawn = client.patch(base, json={"status": "shortlisted"})
            assert withdrawn.status_code == 409
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
