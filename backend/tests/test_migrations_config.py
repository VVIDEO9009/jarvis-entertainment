from pathlib import Path

from alembic.config import Config
from alembic.script import ScriptDirectory


def test_alembic_configuration_loads_with_only_an_additive_migration():
    backend_dir = Path(__file__).resolve().parents[1]
    config = Config(str(backend_dir / "alembic.ini"))
    scripts = ScriptDirectory.from_config(config)

    assert Path(scripts.dir).resolve() == (backend_dir / "migrations").resolve()
    # Keep the legacy create_all schema intact; this first revision is only an
    # additive table migration, not a generated baseline for the existing schema.
    assert scripts.get_heads() == ["20261231_profile_social"]
    assert scripts.get_revision("20261231_profile_social").down_revision == "20261231_wallet_ledger"
    assert scripts.get_revision("20261231_wallet_ledger").down_revision == "20261231_casting_reviews"
    assert scripts.get_revision("20261231_casting_reviews").down_revision == "20261230_trust_safety"
    assert scripts.get_revision("20261230_trust_safety").down_revision == "20261230_push_notification_outbox"

