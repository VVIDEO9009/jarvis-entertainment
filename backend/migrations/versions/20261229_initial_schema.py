"""Create the original JARVIS application schema.

Revision ID: 20261229_initial_schema
Revises:
Create Date: 2026-12-31

This is the original schema before the additive authentication and feature
migrations. Existing create_all databases must be inspected and backed up
before adopting this migration history.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

from app import models  # noqa: F401 - register model metadata
from app.database import Base

revision: str = "20261229_initial_schema"
down_revision: Union[str, None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

_BASE_TABLES = (
    "artist_profiles", "hirer_profiles", "portfolio_items", "uploaded_media",
    "photo_verifications", "casting_projects", "casting_applications",
    "casting_messages", "casting_message_reports", "casting_user_blocks",
    "admin_account_actions", "portfolio_image_reviews", "artist_availability",
    "artist_profile_details", "artist_profile_bios", "artist_profile_visibility",
    "audition_invitations",
)


def upgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)

    # The original users table predates email_verified and token_version;
    # those columns are added by their dedicated follow-up revisions.
    if not inspector.has_table("users"):
        op.create_table(
            "users",
            sa.Column("id", sa.Integer(), nullable=False),
            sa.Column("full_name", sa.String(length=120), nullable=False),
            sa.Column("email", sa.String(length=255), nullable=False),
            sa.Column("phone", sa.String(length=20), nullable=True),
            sa.Column("password_hash", sa.String(length=255), nullable=False),
            sa.Column("role", sa.String(length=20), nullable=False),
            sa.Column("is_active", sa.Boolean(), nullable=False),
            sa.PrimaryKeyConstraint("id"),
            sa.UniqueConstraint("email"),
        )
        op.create_index("ix_users_id", "users", ["id"], unique=False)
        op.create_index("ix_users_email", "users", ["email"], unique=True)

    for table_name in _BASE_TABLES:
        Base.metadata.tables[table_name].create(bind=bind, checkfirst=True)


def downgrade() -> None:
    bind = op.get_bind()
    for table_name in reversed(_BASE_TABLES):
        Base.metadata.tables[table_name].drop(bind=bind, checkfirst=True)
    inspector = sa.inspect(bind)
    if inspector.has_table("users"):
        indexes = {item["name"] for item in inspector.get_indexes("users")}
        for index_name in ("ix_users_email", "ix_users_id"):
            if index_name in indexes:
                op.drop_index(index_name, table_name="users")
        op.drop_table("users")
