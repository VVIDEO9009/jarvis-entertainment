"""PostgreSQL integration test for concurrent per-sender message throttling.

Set TEST_POSTGRES_URL to a disposable PostgreSQL database to run this test.
SQLite is intentionally not used because it does not implement SELECT FOR UPDATE.
"""
import os
import threading
import uuid
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone

import pytest
from sqlalchemy import create_engine, func
from sqlalchemy.orm import sessionmaker

from app.database import Base
from app.models import CastingApplication, CastingMessage, CastingProject, User
from app.routes_messages import enforce_message_rate_limit


def test_postgres_serializes_concurrent_messages_per_sender():
    database_url = os.getenv("TEST_POSTGRES_URL")
    if not database_url:
        pytest.skip("TEST_POSTGRES_URL is not configured; PostgreSQL concurrency test skipped")

    engine = create_engine(database_url, pool_size=20, max_overflow=0, pool_pre_ping=True)
    # This is a disposable CI database. Create the application schema before inserting
    # fixtures; importing the model classes above registers their tables on Base.metadata.
    Base.metadata.create_all(bind=engine)
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    suffix = uuid.uuid4().hex
    db = TestingSession()
    user_ids = []
    project_id = None
    application_id = None

    try:
        hirer = User(
            full_name="Concurrency Test Hirer",
            email=f"hirer-{suffix}@example.test",
            password_hash="test-hash",
            role="hirer",
            is_active=True,
        )
        artist = User(
            full_name="Concurrency Test Artist",
            email=f"artist-{suffix}@example.test",
            password_hash="test-hash",
            role="artist",
            is_active=True,
        )
        db.add_all([hirer, artist])
        db.commit()
        db.refresh(hirer)
        db.refresh(artist)
        user_ids = [hirer.id, artist.id]

        project = CastingProject(
            hirer_user_id=hirer.id,
            title="Concurrent Message Test",
            category="Actor",
            description="PostgreSQL row-lock integration test.",
            city="Ayodhya",
            status="open",
        )
        db.add(project)
        db.commit()
        db.refresh(project)
        project_id = project.id

        application = CastingApplication(
            project_id=project.id,
            artist_user_id=artist.id,
            message="Concurrency test application.",
            status="submitted",
        )
        db.add(application)
        db.commit()
        db.refresh(application)
        application_id = application.id
        artist_id = artist.id
        db.close()
        db = None

        worker_count = 20
        start_together = threading.Barrier(worker_count)

        def attempt_send(index: int) -> bool:
            session = TestingSession()
            try:
                start_together.wait(timeout=15)
                sender = session.get(User, artist_id)
                enforce_message_rate_limit(sender, session)
                session.add(CastingMessage(
                    application_id=application_id,
                    sender_user_id=artist_id,
                    body=f"Concurrent message {index}",
                    created_at=datetime.now(timezone.utc),
                ))
                session.commit()
                return True
            except Exception as exc:
                session.rollback()
                from fastapi import HTTPException
                if isinstance(exc, HTTPException) and exc.status_code == 429:
                    return False
                raise
            finally:
                session.close()

        with ThreadPoolExecutor(max_workers=worker_count) as executor:
            outcomes = list(executor.map(attempt_send, range(worker_count)))

        assert sum(outcomes) == 15
        assert sum(not outcome for outcome in outcomes) == 5

        verify = TestingSession()
        try:
            accepted_count = verify.query(func.count(CastingMessage.id)).filter(
                CastingMessage.sender_user_id == artist_id,
                CastingMessage.application_id == application_id,
            ).scalar()
            assert accepted_count == 15
        finally:
            verify.close()
    finally:
        if db is not None:
            db.close()
        cleanup = TestingSession()
        try:
            if application_id is not None:
                cleanup.query(CastingMessage).filter(
                    CastingMessage.application_id == application_id
                ).delete(synchronize_session=False)
                cleanup.query(CastingApplication).filter(
                    CastingApplication.id == application_id
                ).delete(synchronize_session=False)
            if project_id is not None:
                cleanup.query(CastingProject).filter(
                    CastingProject.id == project_id
                ).delete(synchronize_session=False)
            if user_ids:
                cleanup.query(User).filter(User.id.in_(user_ids)).delete(
                    synchronize_session=False
                )
            cleanup.commit()
        finally:
            cleanup.close()
            engine.dispose()
