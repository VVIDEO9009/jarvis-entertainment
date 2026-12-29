from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.admin_security import get_admin_user
from app.database import Base, get_db
from app.main import app
from app.models import (
    CastingApplication,
    CastingMessage,
    CastingMessageReport,
    CastingProject,
    User,
)


def test_risk_signals_only_surface_repeated_independent_pending_reports():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    admin = User(
        full_name="Safety Admin",
        email="safety-admin@example.test",
        password_hash="test-hash",
        role="admin",
        is_active=True,
    )
    target = User(
        full_name="Reported User",
        email="reported-user@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    hirer = User(
        full_name="Safety Hirer",
        email="safety-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    reporter_one = User(
        full_name="Reporter One",
        email="reporter-one@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    reporter_two = User(
        full_name="Reporter Two",
        email="reporter-two@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([admin, target, hirer, reporter_one, reporter_two])
    db.commit()
    db.refresh(admin)
    db.refresh(target)
    db.refresh(hirer)
    db.refresh(reporter_one)
    db.refresh(reporter_two)

    project = CastingProject(
        hirer_user_id=hirer.id,
        title="Safety Review Project",
        category="Acting",
        description="A sample casting project for safety review testing.",
        city="Ayodhya",
        status="open",
    )
    db.add(project)
    db.commit()
    db.refresh(project)
    application = CastingApplication(
        project_id=project.id,
        artist_user_id=target.id,
        message="I would like to audition for this project.",
        status="submitted",
    )
    db.add(application)
    db.commit()
    db.refresh(application)

    first_message = CastingMessage(
        application_id=application.id,
        sender_user_id=target.id,
        body="Please send the requested audition details.",
    )
    second_message = CastingMessage(
        application_id=application.id,
        sender_user_id=target.id,
        body="Following up about the audition details.",
    )
    db.add_all([first_message, second_message])
    db.commit()
    db.refresh(first_message)
    db.refresh(second_message)
    db.add_all([
        CastingMessageReport(
            message_id=first_message.id,
            reporter_user_id=reporter_one.id,
            reason="inappropriate",
            status="pending",
        ),
        CastingMessageReport(
            message_id=second_message.id,
            reporter_user_id=reporter_two.id,
            reason="harassment",
            status="pending",
        ),
    ])
    db.commit()

    def override_db():
        session = testing_session()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_admin_user] = lambda: admin
    try:
        with TestClient(app) as client:
            response = client.get("/api/v1/admin/risk-signals")
            assert response.status_code == 200
            signals = response.json()
            assert len(signals) == 1
            assert signals[0]["user_id"] == target.id
            assert signals[0]["pending_report_count"] == 2
            assert signals[0]["distinct_reporters"] == 2
            assert signals[0]["distinct_messages"] == 2
            assert signals[0]["review_recommended"] is True
            assert "not proof" in signals[0]["notice"]
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
