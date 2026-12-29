from sqlalchemy import Column, Integer, MetaData, String, Table, create_engine

from app.schema_audit import audit_schema


def test_schema_audit_reports_missing_tables_and_columns_without_mutating_database():
    metadata = MetaData()
    Table(
        "users",
        metadata,
        Column("id", Integer, primary_key=True),
        Column("email", String(255), nullable=False),
    )
    Table(
        "artist_profiles",
        metadata,
        Column("id", Integer, primary_key=True),
        Column("user_id", Integer, nullable=False),
    )

    engine = create_engine("sqlite://")
    with engine.begin() as connection:
        connection.exec_driver_sql(
            "CREATE TABLE users (id INTEGER PRIMARY KEY)"
        )

    report = audit_schema(engine, metadata)

    assert report["compatible"] is False
    assert report["database_is_modified"] is False
    assert report["missing_tables"] == ["artist_profiles"]
    assert report["missing_columns"] == {"users": ["email"]}

    inspector = ___engine_inspector(engine)
    assert inspector.get_table_names() == ["users"]
    assert [column["name"] for column in inspector.get_columns("users")] == ["id"]


def test_schema_audit_accepts_present_tables_and_columns():
    metadata = MetaData()
    Table(
        "users",
        metadata,
        Column("id", Integer, primary_key=True),
        Column("email", String(255), nullable=False),
    )
    engine = create_engine("sqlite://")
    metadata.create_all(engine)

    report = audit_schema(engine, metadata)

    assert report["compatible"] is True
    assert report["missing_tables"] == []
    assert report["missing_columns"] == {}
    assert report["extra_tables"] == []


def __engine_inspector(engine):
    from sqlalchemy import inspect

    return inspect(engine)
