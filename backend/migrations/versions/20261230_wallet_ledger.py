"""Add append-only INR wallet ledger.

Revision ID: 20261230_wallet_ledger
Revises: 20261229_in_app_notifications

For fresh databases the initial ORM baseline already creates these tables;
this revision validates that they exist. For databases already at the previous
head it creates the two additive wallet tables.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect

revision: str = "20261230_wallet_ledger"
down_revision: Union[str, None] = "20261229_in_app_notifications"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = inspect(bind)
    tables = set(inspector.get_table_names())

    if "wallet_accounts" not in tables:
        op.create_table(
            "wallet_accounts",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="RESTRICT"), nullable=False),
            sa.Column("currency", sa.String(length=3), nullable=False, server_default="INR"),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.UniqueConstraint("user_id", name="uq_wallet_accounts_user"),
        )
        op.create_index("ix_wallet_accounts_id", "wallet_accounts", ["id"])
        op.create_index("ix_wallet_accounts_user_id", "wallet_accounts", ["user_id"])

    inspector = inspect(bind)
    if "wallet_ledger_entries" not in set(inspector.get_table_names()):
        op.create_table(
            "wallet_ledger_entries",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("wallet_id", sa.Integer(), sa.ForeignKey("wallet_accounts.id", ondelete="RESTRICT"), nullable=False),
            sa.Column("entry_type", sa.String(length=10), nullable=False),
            sa.Column("amount_paise", sa.Integer(), nullable=False),
            sa.Column("reference_type", sa.String(length=40), nullable=False),
            sa.Column("reference_id", sa.String(length=120), nullable=False),
            sa.Column("idempotency_key", sa.String(length=120), nullable=False),
            sa.Column("description", sa.String(length=240), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.CheckConstraint("amount_paise > 0", name="ck_wallet_entry_positive_amount"),
            sa.CheckConstraint("entry_type IN ('credit', 'debit')", name="ck_wallet_entry_type"),
            sa.UniqueConstraint("idempotency_key", name="uq_wallet_entry_idempotency"),
        )
        op.create_index("ix_wallet_ledger_entries_id", "wallet_ledger_entries", ["id"])
        op.create_index("ix_wallet_ledger_entries_wallet_id", "wallet_ledger_entries", ["wallet_id"])


def downgrade() -> None:
    # Wallet balances are financial records. Never auto-drop or erase ledger data.
    raise RuntimeError(
        "Wallet ledger downgrade is intentionally disabled. Use a reviewed backup "
        "and an explicit financial-data retention plan."
    )
