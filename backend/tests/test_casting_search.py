from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, get_db
from app.dependencies import get_current_user
from app.main import app
from app.models import CastingProject, User


def test_open_casting_search_covers_brief_and_ranks_title_matches():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    hirer = User(
        full_name="Search Hirer",
        email="search-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    artist = User(
        full_name="Search Artist",
        email="search-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([hirer, artist])
    db.commit()
    db.refresh(hirer)

    title_match = CastingProject(
        hirer_user_id=hirer.id,
        title="Night Shoot Actor",
        category="Actor",
        description="Seeking an actor for a short independent film.",
        city="Ayodhya",
        status="open",
    )
    brief_match = CastingProject(
        hirer_user_id=hirer.id,
        title="Independent Film",
        category="Actor",
        description="The production needs a night shoot performer for one scene.",
        city="Lucknow",
        status="open",
    )
    db.add_all([title_match, brief_match])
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
            response = client.get("/api/v1/casting-projects/open", params={"q": "night"})
            assert response.status_code == 200
            results = response.json()
            assert [row["title"] for row in results] == [
                "Night Shoot Actor",
                "Independent Film",
            ]
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)


def test_open_casting_search_matches_terms_across_fields():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    hirer = User(
        full_name="Multi Search Hirer",
        email="multi-search-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    artist = User(
        full_name="Multi Search Artist",
        email="multi-search-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([hirer, artist])
    db.commit()
    db.refresh(hirer)

    expected = CastingProject(
        hirer_user_id=hirer.id,
        title="Independent Film",
        category="Actor",
        description="Supporting role in a short film.",
        city="Lucknow",
        status="open",
    )
    unrelated = CastingProject(
        hirer_user_id=hirer.id,
        title="Singer Needed",
        category="Singer",
        description="Music video performance.",
        city="Ayodhya",
        status="open",
    )
    db.add_all([expected, unrelated])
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
            response = client.get(
                "/api/v1/casting-projects/open",
                params={"q": "actor lucknow"},
            )
            assert response.status_code == 200
            assert [row["title"] for row in response.json()] == ["Independent Film"]
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)

def test_open_casting_search_supports_hindi_terms():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    hirer = User(
        full_name="Hindi Search Hirer",
        email="hindi-search-hirer@example.test",
        password_hash="test-hash",
        role="hirer",
        is_active=True,
    )
    artist = User(
        full_name="Hindi Search Artist",
        email="hindi-search-artist@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add_all([hirer, artist])
    db.commit()
    db.refresh(hirer)

    project = CastingProject(
        hirer_user_id=hirer.id,
        title="फिल्म अभिनेता",
        category="अभिनेता",
        description="लघु फिल्म के लिए कलाकार चाहिए।",
        city="लखनऊ",
        status="open",
    )
    db.add(project)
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
            response = client.get(
                "/api/v1/casting-projects/open",
                params={"q": "अभिनेता लखनऊ"},
            )
            assert response.status_code == 200
            assert [row["title"] for row in response.json()] == ["फिल्म अभिनेता"]
    finally:
        app.dependency_overrides.clear()
        db.close()
        Base.metadata.drop_all(bind=engine)
