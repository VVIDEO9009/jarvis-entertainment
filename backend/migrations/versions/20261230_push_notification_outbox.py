"""Create device-token registry and durable push notification outbox.

Revision ID: 20261230_push_notification_outbox
Revises: 20261229_in_app_notifications
Create Date: 2026-12-30
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "20261230_push_notification_outbox"
down_revision: Union[str, None] = "20261229_in_app_notifications"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)

    if not inspector.has_table("push_device_tokens"):
        op.create_table(
            "push_device_tokens",
            sa.Column("id", sa.Integer(), nullable=False),
            sa.Column("user_id", sa.Integer(), nullable=False),
            sa.Column("token", sa.String(length=4096), nullable=False),
            sa.Column("platform", sa.String(length=20), nullable=False),
            sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("id"),
            sa.UniqueConstraint("token", name="uq_push_device_tokens_token"),
        )
    inspector = sa.inspect(bind)
    if inspector.has_table("push_device_tokens"):
        indexes = {item["name"] for item in inspector.get_indexes("push_device_tokens")}
        for name, columns in (
            ("ix_push_device_tokens_id", ["id"]),
            ("ix_push_device_tokens_user_id", ["user_id"]),
            ("ix_push_device_tokens_is_active", ["is_active"]),
        ):
            if name not in indexes:
                op.create_index(name, "push_device_tokens", columns, unique=False)

    inspector = sa.inspect(bind)
    if not inspector.has_table("push_notification_outbox"):
        op.create_table(
            "push_notification_outbox",
            sa.Column("id", sa.Integer(), nullable=False),
            sa.Column("notification_id", sa.Integer(), nullable=False),
            sa.Column("status", sa.String(length=20), nullable=False, server_default="pending"),
            sa.Column("attempts", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("available_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("locked_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("sent_device_ids", sa.Text(), nullable=False, server_default="[]"),
            sa.Column("last_error", sa.String(length=300), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["notification_id"], ["notifications.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("id"),
            sa.UniqueConstraint("notification_id", name="uq_push_outbox_notification"),
        )
    inspector = sa.inspect(bind)
    if inspector.has_table("push_notification_outbox"):
        indexes = {item["name"] for item in inspector.get_indexes("push_notification_outbox")}
        for name, columns in (
            ("ix_push_notification_outbox_id", ["id"]),
            ("ix_push_outbox_due", ["status", "available_at"]),
        ):
            if name not in indexes:
                op.create_index(name, "push_notification_outbox", columns, unique=False)


def downgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    if inspector.has_table("push_notification_outbox"):
        indexes = {item["name"] for item in inspector.get_indexes("push_notification_outbox")}
        for name in ("ix_push_outbox_due", "ix_push_notification_outbox_id"):
            if name in indexes:
                op.drop_index(name, table_name="push_notification_outbox")
        op.drop_table("push_notification_outbox")
    inspector = sa.inspect(bind)
    if inspector.has_table("push_device_tokens"):
        indexes = {item["name"] for item in inspector.get_indexes("push_device_tokens")}
        for name in ("ix_push_device_tokens_is_active", "ix_push_device_tokens_user_id", "ix_push_device_tokens_id"):
            if name in indexes:
                op.drop_index(name, table_name="push_device_tokens")
        op.drop_table("push_device_tokens")
