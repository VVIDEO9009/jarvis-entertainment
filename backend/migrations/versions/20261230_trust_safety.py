"""Add hirer verification and project trust-safety reports.

Revision ID: 20261230_trust_safety
Revises: 20261229_in_app_notifications
Create Date: 2026-12-30
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "20261230_trust_safety"
down_revision: Union[str, None] = "20261229_in_app_notifications"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("casting_projects", sa.Column("safety_risk_flags", sa.String(length=300), nullable=True))
    op.create_table(
        "hirer_verifications",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("organization_name", sa.String(length=160), nullable=False),
        sa.Column("organization_type", sa.String(length=100), nullable=False),
        sa.Column("website_url", sa.String(length=500), nullable=True),
        sa.Column("public_registration_reference", sa.String(length=100), nullable=True),
        sa.Column("status", sa.String(length=20), nullable=False),
        sa.Column("review_note", sa.String(length=500), nullable=True),
        sa.Column("reviewed_by", sa.Integer(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["reviewed_by"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("user_id"),
    )
    op.create_index("ix_hirer_verifications_id", "hirer_verifications", ["id"], unique=False)
    op.create_index("ix_hirer_verifications_user_id", "hirer_verifications", ["user_id"], unique=True)
    op.create_index("ix_hirer_verifications_status", "hirer_verifications", ["status"], unique=False)
    op.create_table(
        "casting_project_reports",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("project_id", sa.Integer(), nullable=False),
        sa.Column("reporter_user_id", sa.Integer(), nullable=False),
        sa.Column("reason", sa.String(length=40), nullable=False),
        sa.Column("details", sa.String(length=1000), nullable=True),
        sa.Column("status", sa.String(length=20), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["project_id"], ["casting_projects.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["reporter_user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("project_id", "reporter_user_id", name="uq_project_reporter"),
    )
    op.create_index("ix_casting_project_reports_id", "casting_project_reports", ["id"], unique=False)
    op.create_index("ix_casting_project_reports_project_id", "casting_project_reports", ["project_id"], unique=False)
    op.create_index("ix_casting_project_reports_reporter_user_id", "casting_project_reports", ["reporter_user_id"], unique=False)
    op.create_index("ix_casting_project_reports_status", "casting_project_reports", ["status"], unique=False)


def downgrade() -> None:
    op.drop_index("ix_casting_project_reports_status", table_name="casting_project_reports")
    op.drop_index("ix_casting_project_reports_reporter_user_id", table_name="casting_project_reports")
    op.drop_index("ix_casting_project_reports_project_id", table_name="casting_project_reports")
    op.drop_index("ix_casting_project_reports_id", table_name="casting_project_reports")
    op.drop_table("casting_project_reports")
    op.drop_index("ix_hirer_verifications_status", table_name="hirer_verifications")
    op.drop_index("ix_hirer_verifications_user_id", table_name="hirer_verifications")
    op.drop_index("ix_hirer_verifications_id", table_name="hirer_verifications")
    op.drop_table("hirer_verifications")
    op.drop_column("casting_projects", "safety_risk_flags")
