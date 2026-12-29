"""Compatibility checkpoint for password reset and token versioning.

Revision ID: 20261229_password_reset
Revises: 20261229_email_otp_verification
"""
from typing import Sequence, Union

from alembic import op
from sqlalchemy import inspect

revision: str = "20261229_password_reset"
down_revision: Union[str, None] = "20261229_email_otp_verification"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    inspector = inspect(op.get_bind())
    if not inspector.has_table("password_reset_codes"):
        raise RuntimeError("Baseline is incomplete: password_reset_codes is missing.")
    user_columns = {column["name"] for column in inspector.get_columns("users")}
    if "token_version" not in user_columns:
        raise RuntimeError("Baseline is incomplete: users.token_version is missing.")


def downgrade() -> None:
    # Preserve the baseline schema and application data.
    pass
