"""Add hirer organization verification and casting project reports.

Revision ID: 20261230_trust_safety
Revises: 20261230_push_notification_outbox
Create Date: 2026-12-30
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "20261230_trust_safety"
down_revision: Union[str, None] = "20261230_push_notification_outbox"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "hirer_organization_verifications",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("hirer_user_id", sa.Integer(), nullable=False),
        sa.Column("organization_name", sa.String(length=160), nullable=False),
        sa.Column("organization_type", sa.String(length=80), nullable=False),
        sa.Column("website_url", sa.String(length=500), nullable=False),
        sa.Column("public_reference", sa.String(length=500), nullable=False),
        sa.Column("status", sa.String(length=20), server_default="pending", nullable=False),
        sa.Column("review_note", sa.String(length=500), nullable=True),
        sa.Column("reviewed_by", sa.Integer(), nullable=True),
        sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["hirer_user_id"], ["users.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["reviewed_by"], ["users.id"], ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("hirer_user_id", name="uq_hirer_org_verification_user"),
    )
    op.create_index("ix_hirer_organization_verifications_id", "hirer_organization_verifications", ["id"])
    op.create_index("ix_hirer_organization_verifications_hirer_user_id", "hirer_organization_verifications", ["hirer_user_id"])
    op.create_index("ix_hirer_organization_verifications_status", "hirer_organization_verifications", ["status"])

    op.create_table(
        "casting_project_reports",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("project_id", sa.Integer(), nullable=False),
        sa.Column("reporter_user_id", sa.Integer(), nullable=False),
        sa.Column("reason", sa.String(length=40), nullable=False),
        sa.Column("details", sa.String(length=1000), nullable=True),
        sa.Column("status", sa.String(length=20), server_default="pending", nullable=False),
        sa.Column("admin_decision", sa.String(length=20), nullable=True),
        sa.Column("admin_note", sa.String(length=500), nullable=True),
        sa.Column("reviewed_by", sa.Integer(), nullable=True),
        sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["project_id"], ["casting_projects.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["reporter_user_id"], ["users.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["reviewed_by"], ["users.id"], ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("project_id", "reporter_user_id", name="uq_casting_project_reporter"),
    )
    op.create_index("ix_casting_project_reports_id", "casting_project_reports", ["id"])
    op.create_index("ix_casting_project_reports_project_id", "casting_project_reports", ["project_id"])
    op.create_index("ix_casting_project_reports_reporter_user_id", "casting_project_reports", ["reporter_user_id"])
    op.create_index("ix_casting_project_reports_status", "casting_project_reports", ["status"])
    op.create_index("ix_casting_project_reports_status_created", "casting_project_reports", ["status", "created_at"])


def downgrade() -> None:
    op.drop_index("ix_casting_project_reports_status_created", table_name="casting_project_reports")
    op.drop_index("ix_casting_project_reports_status", table_name="casting_project_reports")
    op.drop_index("ix_casting_project_reports_reporter_user_id", table_name="casting_project_reports")
    op.drop_index("ix_casting_project_reports_project_id", table_name="casting_project_reports")
    op.drop_index("ix_casting_project_reports_id", table_name="casting_project_reports")
    op.drop_table("casting_project_reports")
    op.drop_index("ix_hirer_organization_verifications_status", table_name="hirer_organization_verifications")
    op.drop_index("ix_hirer_organization_verifications_hirer_user_id", table_name="hirer_organization_verifications")
    op.drop_index("ix_hirer_organization_verifications_id", table_name="hirer_organization_verifications")
    op.drop_table("hirer_organization_verifications")
