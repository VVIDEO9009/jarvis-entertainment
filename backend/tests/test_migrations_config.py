from pathlib import Path

from alembic.config import Config
from alembic.script import ScriptDirectory


def test_alembic_configuration_loads_without_assuming_a_baseline():
    backend_dir = Path(__file__).resolve().parents[1]
    config = Config(str(backend_dir / "alembic.ini"))
    scripts = ScriptDirectory.from_config(config)

    assert Path(scripts.dir).resolve() == (backend_dir / "migrations").resolve()
    # No initial migration is generated until the real database schema is audited.
    assert scripts.get_heads() == []
