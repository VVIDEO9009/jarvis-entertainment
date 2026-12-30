"""Add in-app notifications.

Revision ID: 20261229_in_app_notifications
Revises: 20261229_password_reset
Create Date: 2026-12-29
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "20261229_in_app_notifications"
down_revision: Union[str, None] = "20261229_password_reset"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    if not inspector.has_table("notifications"):
        op.create_table(
            "notifications",
            sa.Column("id", sa.Integer(), nullable=False),
            sa.Column("user_id", sa.Integer(), nullable=False),
            sa.Column("title", sa.String(length=120), nullable=False),
            sa.Column("body", sa.String(length=500), nullable=False),
            sa.Column("kind", sa.String(length=40), nullable=False),
            sa.Column("related_type", sa.String(length=40), nullable=True),
            sa.Column("related_id", sa.Integer(), nullable=True),
            sa.Column("is_read", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("id"),
        )

    inspector = sa.inspect(bind)
    existing_indexes = {index["name"] for index in inspector.get_indexes("notifications")}
    for name, columns in (
        ("ix_notifications_id", ["id"]),
        ("ix_notifications_user_id", ["user_id"]),
        ("ix_notifications_is_read", ["is_read"]),
    ):
        if name not in existing_indexes:
            op.create_index(name, "notifications", columns, unique=False)


def downgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    if not inspector.has_table("notifications"):
        return
    existing_indexes = {index["name"] for index in inspector.get_indexes("notifications")}
    for name in ("ix_notifications_is_read", "ix_notifications_user_id", "ix_notifications_id"):
        if name in existing_indexes:
            op.drop_index(name, table_name="notifications")
    op.drop_table("notifications")
