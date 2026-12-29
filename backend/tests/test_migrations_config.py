from pathlib import Path

from alembic.config import Config
from alembic.script import ScriptDirectory


def test_alembic_configuration_loads_with_only_an_additive_migration():
    backend_dir = Path(__file__).resolve().parents[1]
    config = Config(str(backend_dir / "alembic.ini"))
    scripts = ScriptDirectory.from_config(config)

    assert Path(scripts.dir).resolve() == (backend_dir / "migrations").resolve()
    # The wallet ledger is the latest additive migration after the guarded
    # empty-database baseline and notification schema.
    assert scripts.get_heads() == ["20261230_wallet_ledger"]

