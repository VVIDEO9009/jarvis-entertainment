import pytest

from app.database import normalize_database_url


@pytest.mark.parametrize(
    ("source", "expected"),
    [
        (
            "postgresql://user:password@db.example.test:5432/jarvis",
            "postgresql+psycopg://user:password@db.example.test:5432/jarvis",
        ),
        (
            "postgres://user:password@db.example.test:5432/jarvis",
            "postgresql+psycopg://user:password@db.example.test:5432/jarvis",
        ),
        (
            "postgresql+psycopg://user:password@db.example.test:5432/jarvis",
            "postgresql+psycopg://user:password@db.example.test:5432/jarvis",
        ),
        ("sqlite:///./jarvis.db", "sqlite:///./jarvis.db"),
    ],
)
def test_database_url_uses_psycopg_v3_for_provider_postgres_urls(source, expected):
    assert normalize_database_url(source) == expected
