"""Compatibility checkpoint for email verification.

Revision ID: 20261229_email_otp_verification
Revises: 20261229_auth_login_throttle
"""
from typing import Sequence, Union

from alembic import op
from sqlalchemy import inspect

revision: str = "20261229_email_otp_verification"
down_revision: Union[str, None] = "20261229_auth_login_throttle"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    inspector = inspect(op.get_bind())
    if not inspector.has_table("users") or not inspector.has_table("email_verification_codes"):
        raise RuntimeError("Baseline is incomplete: email verification schema is missing.")
    user_columns = {column["name"] for column in inspector.get_columns("users")}
    if "email_verified" not in user_columns:
        raise RuntimeError("Baseline is incomplete: users.email_verified is missing.")


def downgrade() -> None:
    # Preserve the baseline schema and application data.
    pass
