"""Create durable push notification outbox.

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
    if sa.inspect(op.get_bind()).has_table("push_notification_outbox"):
        return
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
    op.create_index("ix_push_notification_outbox_id", "push_notification_outbox", ["id"], unique=False)
    op.create_index(
        "ix_push_outbox_due", "push_notification_outbox", ["status", "available_at"], unique=False
    )


def downgrade() -> None:
    if sa.inspect(op.get_bind()).has_table("push_notification_outbox"):
        op.drop_index("ix_push_outbox_due", table_name="push_notification_outbox")
        op.drop_index("ix_push_notification_outbox_id", table_name="push_notification_outbox")
        op.drop_table("push_notification_outbox")
