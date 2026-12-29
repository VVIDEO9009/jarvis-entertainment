"""Compatibility checkpoint for persistent login throttling.

Revision ID: 20261229_auth_login_throttle
Revises: 20261230_initial_schema
"""
from typing import Sequence, Union

from alembic import op
from sqlalchemy import inspect

revision: str = "20261229_auth_login_throttle"
down_revision: Union[str, None] = "20261230_initial_schema"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # The initial baseline creates the complete current ORM schema.
    if not inspect(op.get_bind()).has_table("auth_login_attempts"):
        raise RuntimeError("Baseline is incomplete: auth_login_attempts is missing.")


def downgrade() -> None:
    # Preserve the baseline schema and application data.
    pass
