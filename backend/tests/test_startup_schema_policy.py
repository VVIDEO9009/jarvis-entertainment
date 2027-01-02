import pytest

from app.main import _auto_create_tables_enabled, _push_worker_settings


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


def test_push_worker_settings_use_documented_environment_names(monkeypatch):
    monkeypatch.setenv("PUSH_WORKER_POLL_SECONDS", "12")
    monkeypatch.setenv("PUSH_WORKER_BATCH_SIZE", "40")
    monkeypatch.delenv("PUSH_WORKER_INTERVAL_SECONDS", raising=False)

    assert _push_worker_settings() == (12, 40)


@pytest.mark.parametrize(
    ("poll_seconds", "batch_size", "expected"),
    [
        ("0", "0", (1, 1)),
        ("999", "999", (300, 100)),
        ("invalid", "invalid", (5, 25)),
    ],
)
def test_push_worker_settings_are_bounded_and_invalid_values_fall_back(
    monkeypatch, poll_seconds, batch_size, expected
):
    monkeypatch.setenv("PUSH_WORKER_POLL_SECONDS", poll_seconds)
    monkeypatch.setenv("PUSH_WORKER_BATCH_SIZE", batch_size)

    assert _push_worker_settings() == expected


def test_push_worker_settings_use_defaults_when_missing(monkeypatch):
    monkeypatch.delenv("PUSH_WORKER_POLL_SECONDS", raising=False)
    monkeypatch.delenv("PUSH_WORKER_BATCH_SIZE", raising=False)

    assert _push_worker_settings() == (5, 25)
