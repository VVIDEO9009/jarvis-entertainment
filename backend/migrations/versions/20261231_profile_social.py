"""Add profile photo associations and artist social follows.

Revision ID: 20261231_profile_social
Revises: 20261231_wallet_ledger
Create Date: 2026-12-31
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "20261231_profile_social"
down_revision: Union[str, None] = "20261231_wallet_ledger"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "user_profile_photos",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("uploaded_media_id", sa.Integer(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["uploaded_media_id"], ["uploaded_media.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("user_id", name="uq_user_profile_photos_user_id"),
        sa.UniqueConstraint("uploaded_media_id", name="uq_user_profile_photos_media_id"),
    )
    op.create_index("ix_user_profile_photos_id", "user_profile_photos", ["id"])
    op.create_index("ix_user_profile_photos_user_id", "user_profile_photos", ["user_id"])

    op.create_table(
        "artist_follows",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("artist_user_id", sa.Integer(), nullable=False),
        sa.Column("follower_user_id", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["artist_user_id"], ["users.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["follower_user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("artist_user_id", "follower_user_id", name="uq_artist_follower"),
    )
    op.create_index("ix_artist_follows_id", "artist_follows", ["id"])
    op.create_index("ix_artist_follows_artist_user_id", "artist_follows", ["artist_user_id"])
    op.create_index("ix_artist_follows_follower_user_id", "artist_follows", ["follower_user_id"])


def downgrade() -> None:
    op.drop_index("ix_artist_follows_follower_user_id", table_name="artist_follows")
    op.drop_index("ix_artist_follows_artist_user_id", table_name="artist_follows")
    op.drop_index("ix_artist_follows_id", table_name="artist_follows")
    op.drop_table("artist_follows")
    op.drop_index("ix_user_profile_photos_user_id", table_name="user_profile_photos")
    op.drop_index("ix_user_profile_photos_id", table_name="user_profile_photos")
    op.drop_table("user_profile_photos")
