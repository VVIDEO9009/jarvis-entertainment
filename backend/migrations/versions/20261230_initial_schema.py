"""Create the current application schema on a brand-new database.

Revision ID: 20261230_initial_schema
Revises:
"""
from typing import Sequence, Union

from alembic import op
from sqlalchemy import inspect

from app import models  # noqa: F401 - register all ORM tables
from app.database import Base

revision: str = "20261230_initial_schema"
down_revision: Union[str, None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    existing = sorted(set(inspect(bind).get_table_names()) - {"alembic_version"})
    if existing:
        raise RuntimeError(
            "Refusing to apply the initial schema baseline to a non-empty database. "
            "For an existing database, take a restorable backup and complete a "
            "separately reviewed schema/data adoption plan before stamping any revision. "
            f"Existing tables: {', '.join(existing[:20])}"
        )

    # This baseline represents the current ORM schema. It is intentionally
    # restricted to a truly empty database; create_all never alters existing tables.
    Base.metadata.create_all(bind=bind)


def downgrade() -> None:
    # A destructive drop_all is deliberately not provided for application data.
    raise RuntimeError(
        "The initial schema baseline cannot be downgraded automatically. "
        "Back up data and perform an explicitly reviewed restore/migration instead."
    )
