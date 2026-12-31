"""Add mutual casting completion and participant reviews.

Revision ID: 20261231_casting_reviews
Revises: 20261230_trust_safety
Create Date: 2026-12-31
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "20261231_casting_reviews"
down_revision: Union[str, None] = "20261230_trust_safety"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "casting_completions",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("application_id", sa.Integer(), nullable=False),
        sa.Column("hirer_confirmed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("artist_confirmed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("completed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["application_id"], ["casting_applications.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("application_id"),
    )
    op.create_index("ix_casting_completions_id", "casting_completions", ["id"])
    op.create_index("ix_casting_completions_application_id", "casting_completions", ["application_id"])

    op.create_table(
        "casting_reviews",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("application_id", sa.Integer(), nullable=False),
        sa.Column("reviewer_user_id", sa.Integer(), nullable=False),
        sa.Column("reviewee_user_id", sa.Integer(), nullable=False),
        sa.Column("rating", sa.Integer(), nullable=False),
        sa.Column("comment", sa.String(length=1000), nullable=True),
        sa.Column("moderation_status", sa.String(length=20), server_default="visible", nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["application_id"], ["casting_applications.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["reviewer_user_id"], ["users.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["reviewee_user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("application_id", "reviewer_user_id", name="uq_casting_review_application_reviewer"),
    )
    op.create_index("ix_casting_reviews_id", "casting_reviews", ["id"])
    op.create_index("ix_casting_reviews_application_id", "casting_reviews", ["application_id"])
    op.create_index("ix_casting_reviews_reviewer_user_id", "casting_reviews", ["reviewer_user_id"])
    op.create_index("ix_casting_reviews_reviewee_user_id", "casting_reviews", ["reviewee_user_id"])
    op.create_index("ix_casting_reviews_moderation_status", "casting_reviews", ["moderation_status"])

    op.create_table(
        "casting_review_reports",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("review_id", sa.Integer(), nullable=False),
        sa.Column("reporter_user_id", sa.Integer(), nullable=False),
        sa.Column("reason", sa.String(length=40), nullable=False),
        sa.Column("details", sa.String(length=500), nullable=True),
        sa.Column("status", sa.String(length=20), server_default="pending", nullable=False),
        sa.Column("admin_user_id", sa.Integer(), nullable=True),
        sa.Column("admin_decision", sa.String(length=20), nullable=True),
        sa.Column("admin_note", sa.String(length=500), nullable=True),
        sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["review_id"], ["casting_reviews.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["reporter_user_id"], ["users.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["admin_user_id"], ["users.id"], ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("review_id", "reporter_user_id", name="uq_casting_review_reporter"),
    )
    op.create_index("ix_casting_review_reports_id", "casting_review_reports", ["id"])
    op.create_index("ix_casting_review_reports_review_id", "casting_review_reports", ["review_id"])
    op.create_index("ix_casting_review_reports_reporter_user_id", "casting_review_reports", ["reporter_user_id"])
    op.create_index("ix_casting_review_reports_status", "casting_review_reports", ["status"])


def downgrade() -> None:
    op.drop_index("ix_casting_review_reports_status", table_name="casting_review_reports")
    op.drop_index("ix_casting_review_reports_reporter_user_id", table_name="casting_review_reports")
    op.drop_index("ix_casting_review_reports_review_id", table_name="casting_review_reports")
    op.drop_index("ix_casting_review_reports_id", table_name="casting_review_reports")
    op.drop_table("casting_review_reports")
    op.drop_index("ix_casting_reviews_moderation_status", table_name="casting_reviews")
    op.drop_index("ix_casting_reviews_reviewee_user_id", table_name="casting_reviews")
    op.drop_index("ix_casting_reviews_reviewer_user_id", table_name="casting_reviews")
    op.drop_index("ix_casting_reviews_application_id", table_name="casting_reviews")
    op.drop_index("ix_casting_reviews_id", table_name="casting_reviews")
    op.drop_table("casting_reviews")
    op.drop_index("ix_casting_completions_application_id", table_name="casting_completions")
    op.drop_index("ix_casting_completions_id", table_name="casting_completions")
    op.drop_table("casting_completions")
