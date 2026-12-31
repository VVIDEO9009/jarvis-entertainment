"""Add persistent login throttling buckets.

Revision ID: 20261229_auth_login_throttle
Revises: 20261229_initial_schema
Create Date: 2026-12-29
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "20261229_auth_login_throttle"
down_revision: Union[str, None] = "20261229_initial_schema"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    if sa.inspect(op.get_bind()).has_table("auth_login_attempts"):
        return
    op.create_table(
        "auth_login_attempts",
        sa.Column("bucket_key", sa.String(length=64), nullable=False),
        sa.Column("window_started_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("failed_attempts", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("blocked_until", sa.DateTime(timezone=True), nullable=True),
        sa.PrimaryKeyConstraint("bucket_key"),
    )


def downgrade() -> None:
    if sa.inspect(op.get_bind()).has_table("auth_login_attempts"):
        op.drop_table("auth_login_attempts")
