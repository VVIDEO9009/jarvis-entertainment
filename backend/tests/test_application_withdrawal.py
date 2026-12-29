from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import CastingApplication, CastingProject, User


def test_artist_can_withdraw_only_their_pending_or_shortlisted_application():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    hirer = User(
        full_name="Casting Hirer",
        email="withdraw-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    artist = User(
        full_name="Casting Artist",
        email="withdraw-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    another_artist = User(
        full_name="Another Artist",
        email="withdraw-other@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([hirer, artist, another_artist])
    db.commit()
    db.refresh(hirer)
    db.refresh(artist)
    db.refresh(another_artist)

    project = CastingProject(
        hirer_user_id=hirer.id,
        title="Feature Film Casting",
        category="Actor",
        description="Seeking an experienced actor for a feature film role.",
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
    shortlisted = CastingApplication(
        project_id=project.id,
        artist_user_id=another_artist.id,
        message="I have relevant acting experience.",
        status="shortlisted",
    )
    db.add_all([application, shortlisted])
    db.commit()
    db.refresh(application)
    db.refresh(shortlisted)

    current = {"user": artist}

    def override_db():
        session = TestingSession()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: current["user"]
    try:
        with TestClient(app) as client:
            # A different artist cannot withdraw somebody else's application.
            current["user"] = another_artist
            not_owner = client.patch(
                f"/api/v1/casting-projects/{project.id}/applications/withdraw"
            )
            assert not_owner.status_code == 200
            assert not_owner.json()["status"] == "withdrawn"

            current["user"] = artist
            withdrawn = client.patch(
                f"/api/v1/casting-projects/{project.id}/applications/withdraw"
            )
            assert withdrawn.status_code == 200
            assert withdrawn.json()["status"] == "withdrawn"

            # Withdrawn applications remain in the artist's history.
            mine = client.get("/api/v1/casting-projects/my-applications")
            assert mine.status_code == 200
            assert any(
                row["id"] == application.id and row["status"] == "withdrawn"
                for row in mine.json()
            )

            # The hirer no longer sees withdrawn applications in the applicant list.
            current["user"] = hirer
            applicants = client.get(
                f"/api/v1/casting-projects/{project.id}/applications"
            )
            assert applicants.status_code == 200
            assert all(row["status"] != "withdrawn" for row in applicants.json())

            # A selected/rejected application cannot be withdrawn.
            current["user"] = artist
            session = TestingSession()
            selected = session.query(CastingApplication).filter_by(id=application.id).first()
            selected.status = "selected"
            session.commit()
            session.close()
            locked = client.patch(
                f"/api/v1/casting-projects/{project.id}/applications/withdraw"
            )
            assert locked.status_code == 409

            # Only artists may use this endpoint.
            current["user"] = hirer
            forbidden = client.patch(
                f"/api/v1/casting-projects/{project.id}/applications/withdraw"
            )
            assert forbidden.status_code == 403

            # Unknown project/application returns 404.
            current["user"] = artist
            missing = client.patch(
                "/api/v1/casting-projects/99999/applications/withdraw"
            )
            assert missing.status_code == 404
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
