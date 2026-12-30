"""Regression tests for private upload storage configuration."""
import importlib
import os
from pathlib import Path

import pytest

from app import routes_portfolio


@pytest.fixture(autouse=True)
def restore_upload_storage_module():
    """Restore both the environment and reloaded module after every test."""
    original = os.environ.get("UPLOAD_STORAGE_DIR")
    yield
    if original is None:
        os.environ.pop("UPLOAD_STORAGE_DIR", None)
    else:
        os.environ["UPLOAD_STORAGE_DIR"] = original
    importlib.reload(routes_portfolio)


def test_upload_storage_dir_uses_configured_absolute_path(monkeypatch, tmp_path):
    configured = tmp_path / "private-media"
    monkeypatch.setenv("UPLOAD_STORAGE_DIR", str(configured))

    module = importlib.reload(routes_portfolio)

    assert module.PRIVATE_UPLOAD_DIR == configured.resolve()
    assert module.QUARANTINE_DIR == configured.resolve() / "quarantine"
    assert module.PRIVATE_UPLOAD_DIR.is_absolute()


def test_upload_storage_dir_defaults_to_private_backend_directory(monkeypatch):
    monkeypatch.delenv("UPLOAD_STORAGE_DIR", raising=False)

    module = importlib.reload(routes_portfolio)
    expected = Path(module.__file__).resolve().parent.parent / "private_uploads"

    assert module.PRIVATE_UPLOAD_DIR == expected.resolve()
    assert module.QUARANTINE_DIR == expected.resolve() / "quarantine"


def test_upload_storage_path_does_not_create_directories_on_import(monkeypatch, tmp_path):
    configured = tmp_path / "not-created"
    monkeypatch.setenv("UPLOAD_STORAGE_DIR", str(configured))

    module = importlib.reload(routes_portfolio)

    assert module.PRIVATE_UPLOAD_DIR == configured.resolve()
    assert not configured.exists()
