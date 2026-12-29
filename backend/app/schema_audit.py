"""Read-only database schema comparison against the application's SQLAlchemy models.

This module never creates, alters, or drops database objects. It is a pre-migration
inspection aid; a compatible report is not a substitute for reviewing migration
history, constraints, indexes, data, or taking a backup.
"""
from __future__ import annotations

import json
from typing import Any

from sqlalchemy import inspect
from sqlalchemy.engine import Engine

from . import models as _models  # noqa: F401 - register all model metadata
from .database import Base, engine


def audit_schema(bind: Engine, metadata: Any = Base.metadata) -> dict[str, Any]:
    """Report missing tables/columns and extra tables without modifying the DB."""
    inspector = inspect(bind)
    existing_tables = set(inspector.get_table_names())
    expected_tables = {table.name: table for table in metadata.sorted_tables}

    missing_tables = sorted(set(expected_tables) - existing_tables)
    missing_columns: dict[str, list[str]] = {}

    for table_name, table in expected_tables.items():
        if table_name not in existing_tables:
            continue
        actual_columns = {column["name"] for column in inspector.get_columns(table_name)}
        absent = sorted({column.name for column in table.columns} - actual_columns)
        if absent:
            missing_columns[table_name] = absent

    extra_tables = sorted(existing_tables - set(expected_tables) - {"alembic_version"})
    compatible = not missing_tables and not missing_columns

    return {
        "compatible": compatible,
        "database_is_modified": False,
        "expected_table_count": len(expected_tables),
        "existing_table_count": len(existing_tables),
        "missing_tables": missing_tables,
        "missing_columns": missing_columns,
        "extra_tables": extra_tables,
        "limitations": [
            "Checks table and column presence only; it does not compare types, nullability, "
            "defaults, indexes, constraints, foreign keys, or data.",
            "A compatible result does not prove that Alembic history is safe to apply.",
            "Review the database, take a verified backup, and use a reviewed migration plan "
            "before any schema change.",
        ],
    }


def main() -> int:
    report = audit_schema(engine)
    print(json.dumps(report, indent=2))
    return 0 if report["compatible"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
