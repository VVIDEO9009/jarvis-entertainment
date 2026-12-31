import pytest

from app.main import _auto_create_tables_enabled


@pytest.mark.parametrize("value", ["1", "true", "TRUE", "yes", "on"])
def test_auto_create_tables_requires_explicit_truthy_opt_in(monkeypatch, value):
    monkeypatch.setenv("AUTO_CREATE_TABLES", value)

    assert _auto_create_tables_enabled() is True


@pytest.mark.parametrize("value", ["0", "false", "no", "off", "", "unexpected"])
def test_auto_create_tables_is_disabled_for_false_or_invalid_values(monkeypatch, value):
    monkeypatch.setenv("AUTO_CREATE_TABLES", value)

    assert _auto_create_tables_enabled() is False


def test_auto_create_tables_is_disabled_when_setting_is_missing(monkeypatch):
    monkeypatch.delenv("AUTO_CREATE_TABLES", raising=False)

    assert _auto_create_tables_enabled() is False
