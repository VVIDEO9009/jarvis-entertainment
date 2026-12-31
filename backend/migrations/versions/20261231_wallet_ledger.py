"""Add wallet accounts and append-only payment transaction records.

Revision ID: 20261231_wallet_ledger
Revises: 20261231_casting_reviews
Create Date: 2026-12-31
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "20261231_wallet_ledger"
down_revision: Union[str, None] = "20261231_casting_reviews"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "wallet_accounts",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("currency", sa.String(length=3), server_default="INR", nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="RESTRICT"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("user_id", name="uq_wallet_accounts_user_id"),
    )
    op.create_index("ix_wallet_accounts_id", "wallet_accounts", ["id"])
    op.create_index("ix_wallet_accounts_user_id", "wallet_accounts", ["user_id"])

    op.create_table(
        "wallet_transactions",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("wallet_id", sa.Integer(), nullable=False),
        sa.Column("direction", sa.String(length=10), nullable=False),
        sa.Column("amount_paise", sa.Integer(), nullable=False),
        sa.Column("currency", sa.String(length=3), server_default="INR", nullable=False),
        sa.Column("status", sa.String(length=12), server_default="pending", nullable=False),
        sa.Column("provider", sa.String(length=40), nullable=True),
        sa.Column("provider_reference", sa.String(length=160), nullable=True),
        sa.Column("idempotency_key", sa.String(length=128), nullable=False),
        sa.Column("description", sa.String(length=240), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint("direction IN ('credit', 'debit')", name="ck_wallet_tx_direction"),
        sa.CheckConstraint("amount_paise > 0", name="ck_wallet_tx_amount_positive"),
        sa.CheckConstraint("status IN ('pending', 'posted', 'failed', 'reversed')", name="ck_wallet_tx_status"),
        sa.ForeignKeyConstraint(["wallet_id"], ["wallet_accounts.id"], ondelete="RESTRICT"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("idempotency_key", name="uq_wallet_tx_idempotency_key"),
    )
    op.create_index("ix_wallet_transactions_id", "wallet_transactions", ["id"])
    op.create_index("ix_wallet_transactions_wallet_created", "wallet_transactions", ["wallet_id", "created_at"])
    op.create_index("ix_wallet_transactions_status", "wallet_transactions", ["status"])

    # A pending record may make one controlled transition to a terminal state.
    # Financial identity/provider fields are immutable, and rows are never deletable.
    bind = op.get_bind()
    if bind.dialect.name == "sqlite":
        op.execute("""
            CREATE TRIGGER wallet_transactions_no_delete
            BEFORE DELETE ON wallet_transactions
            BEGIN
                SELECT RAISE(ABORT, 'wallet transactions are append-only');
            END
        """)
        op.execute("""
            CREATE TRIGGER wallet_transactions_guard_update
            BEFORE UPDATE ON wallet_transactions
            WHEN OLD.status <> 'pending'
              OR NEW.status NOT IN ('posted', 'failed', 'reversed')
              OR NEW.id <> OLD.id
              OR NEW.wallet_id <> OLD.wallet_id
              OR NEW.direction <> OLD.direction
              OR NEW.amount_paise <> OLD.amount_paise
              OR NEW.currency <> OLD.currency
              OR NEW.provider IS NOT OLD.provider
              OR NEW.provider_reference IS NOT OLD.provider_reference
              OR NEW.idempotency_key <> OLD.idempotency_key
              OR NEW.description IS NOT OLD.description
              OR NEW.created_at <> OLD.created_at
            BEGIN
                SELECT RAISE(ABORT, 'wallet transaction update is not permitted');
            END
        """)
    elif bind.dialect.name == "postgresql":
        op.execute("""
            CREATE FUNCTION wallet_transactions_guard_append_only()
            RETURNS trigger AS $$
            BEGIN
                IF TG_OP = 'DELETE' THEN
                    RAISE EXCEPTION 'wallet transactions are append-only';
                END IF;
                IF OLD.status <> 'pending'
                   OR NEW.status NOT IN ('posted', 'failed', 'reversed')
                   OR NEW.id IS DISTINCT FROM OLD.id
                   OR NEW.wallet_id IS DISTINCT FROM OLD.wallet_id
                   OR NEW.direction IS DISTINCT FROM OLD.direction
                   OR NEW.amount_paise IS DISTINCT FROM OLD.amount_paise
                   OR NEW.currency IS DISTINCT FROM OLD.currency
                   OR NEW.provider IS DISTINCT FROM OLD.provider
                   OR NEW.provider_reference IS DISTINCT FROM OLD.provider_reference
                   OR NEW.idempotency_key IS DISTINCT FROM OLD.idempotency_key
                   OR NEW.description IS DISTINCT FROM OLD.description
                   OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
                    RAISE EXCEPTION 'wallet transaction update is not permitted';
                END IF;
                RETURN NEW;
            END;
            $$ LANGUAGE plpgsql
        """)
        op.execute("""
            CREATE TRIGGER wallet_transactions_append_only
            BEFORE UPDATE OR DELETE ON wallet_transactions
            FOR EACH ROW EXECUTE FUNCTION wallet_transactions_guard_append_only()
        """)


def downgrade() -> None:
    bind = op.get_bind()
    if bind.dialect.name == "sqlite":
        op.execute("DROP TRIGGER IF EXISTS wallet_transactions_guard_update")
        op.execute("DROP TRIGGER IF EXISTS wallet_transactions_no_delete")
    elif bind.dialect.name == "postgresql":
        op.execute("DROP TRIGGER IF EXISTS wallet_transactions_append_only ON wallet_transactions")
        op.execute("DROP FUNCTION IF EXISTS wallet_transactions_guard_append_only()")
    op.drop_index("ix_wallet_transactions_status", table_name="wallet_transactions")
    op.drop_index("ix_wallet_transactions_wallet_created", table_name="wallet_transactions")
    op.drop_index("ix_wallet_transactions_id", table_name="wallet_transactions")
    op.drop_table("wallet_transactions")
    op.drop_index("ix_wallet_accounts_user_id", table_name="wallet_accounts")
    op.drop_index("ix_wallet_accounts_id", table_name="wallet_accounts")
    op.drop_table("wallet_accounts")
