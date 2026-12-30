"""Add a dedicated persistent AI request-rate-limit bucket table.

Revision ID: 20261230_ai_rate_limit
Revises: 20261230_wallet_ledger

Fresh databases already receive this table from the guarded ORM baseline.
Existing databases at the previous head get this additive table here.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect

revision: str = "20261230_ai_rate_limit"
down_revision: Union[str, None] = "20261230_wallet_ledger"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = inspect(bind)
    if "ai_request_buckets" not in set(inspector.get_table_names()):
        op.create_table(
            "ai_request_buckets",
            sa.Column("bucket_key", sa.String(length=64), primary_key=True),
            sa.Column("window_started_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("failed_attempts", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("blocked_until", sa.DateTime(timezone=True), nullable=True),
        )


def downgrade() -> None:
    # Preserve operational rate-limit state; rollback requires an explicit plan.
    raise RuntimeError(
        "AI rate-limit bucket downgrade is intentionally disabled. "
        "Use a reviewed schema rollback plan."
    )
