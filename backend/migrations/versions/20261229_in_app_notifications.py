"""Compatibility checkpoint for in-app notifications.

Revision ID: 20261229_in_app_notifications
Revises: 20261229_password_reset
"""
from typing import Sequence, Union

from alembic import op
from sqlalchemy import inspect

revision: str = "20261229_in_app_notifications"
down_revision: Union[str, None] = "20261229_password_reset"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    if not inspect(op.get_bind()).has_table("notifications"):
        raise RuntimeError("Baseline is incomplete: notifications table is missing.")


def downgrade() -> None:
    # Preserve the baseline schema and application data.
    pass
