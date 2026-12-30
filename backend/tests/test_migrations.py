import os
import subprocess
import sys

from sqlalchemy import create_engine, inspect, text


def _run_upgrade(database_url: str, backend_dir: str) -> subprocess.CompletedProcess[str]:
    env = os.environ.copy()
    env.update(
        {
            "DATABASE_URL": database_url,
            "JWT_SECRET": "migration-test-only-secret",
            "PYTHONPATH": backend_dir,
        }
    )
    return subprocess.run(
        [sys.executable, "-m", "alembic", "-c", "alembic.ini", "upgrade", "head"],
        cwd=backend_dir,
        env=env,
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )


def test_alembic_upgrade_builds_current_schema_on_empty_database(tmp_path):
    backend_dir = os.path.dirname(os.path.dirname(__file__))
    database_path = tmp_path / "fresh.sqlite3"
    database_url = f"sqlite:///{database_path}"

    result = _run_upgrade(database_url, backend_dir)

    assert result.returncode == 0, result.stdout + result.stderr
    engine = create_engine(database_url)
    try:
        inspector = inspect(engine)
        tables = set(inspector.get_table_names())
        assert "users" in tables
        assert "artist_profiles" in tables
        assert "casting_projects" in tables
        assert "notifications" in tables
        assert "wallet_accounts" in tables
        assert "wallet_ledger_entries" in tables
        assert "auth_login_attempts" in tables
        assert "ai_request_buckets" in tables
        assert "email_verification_codes" in tables
        assert "password_reset_codes" in tables
        user_columns = {column["name"] for column in inspector.get_columns("users")}
        assert {"email_verified", "token_version"} <= user_columns
        with engine.connect() as connection:
            version = connection.execute(text("SELECT version_num FROM alembic_version")).scalar_one()
        assert version == "20261230_ai_rate_limit"
    finally:
        engine.dispose()


def test_initial_baseline_refuses_non_empty_unversioned_database(tmp_path):
    backend_dir = os.path.dirname(os.path.dirname(__file__))
    database_path = tmp_path / "legacy.sqlite3"
    database_url = f"sqlite:///{database_path}"
    engine = create_engine(database_url)
    try:
        with engine.begin() as connection:
            connection.execute(text("CREATE TABLE legacy_records (id INTEGER PRIMARY KEY, note TEXT)"))
            connection.execute(text("INSERT INTO legacy_records (id, note) VALUES (1, 'keep me')"))
    finally:
        engine.dispose()

    result = _run_upgrade(database_url, backend_dir)

    assert result.returncode != 0
    assert "Refusing to apply the initial schema baseline" in result.stdout + result.stderr

    engine = create_engine(database_url)
    try:
        inspector = inspect(engine)
        assert "legacy_records" in inspector.get_table_names()
        assert "users" not in inspector.get_table_names()
        with engine.connect() as connection:
            note = connection.execute(
                text("SELECT note FROM legacy_records WHERE id = 1")
            ).scalar_one()
        assert note == "keep me"
    finally:
        engine.dispose()
