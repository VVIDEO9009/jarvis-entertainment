"""Create the original JARVIS application schema.

Revision ID: 20261229_initial_schema
Revises:
Create Date: 2026-12-31
"""
from typing import Sequence, Union

from alembic import op
from app import models  # noqa: F401
from app.database import Base

revision: str = "20261229_initial_schema"
down_revision: Union[str, None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

_BASE_TABLES = (
    "users", "artist_profiles", "hirer_profiles", "portfolio_items",
    "uploaded_media", "photo_verifications", "casting_projects",
    "casting_applications", "casting_messages", "casting_message_reports",
    "casting_user_blocks", "admin_account_actions", "portfolio_image_reviews",
    "artist_availability", "artist_profile_details", "artist_profile_bios",
    "artist_profile_visibility", "audition_invitations",
)


def upgrade() -> None:
    bind = op.get_bind()
    for table_name in _BASE_TABLES:
        Base.metadata.tables[table_name].create(bind=bind, checkfirst=True)


def downgrade() -> None:
    bind = op.get_bind()
    for table_name in reversed(_BASE_TABLES):
        Base.metadata.tables[table_name].drop(bind=bind, checkfirst=True)
