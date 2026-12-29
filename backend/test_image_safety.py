from app.image_safety import (
    _available_ocr_languages,
    _contact_categories,
    _resize_for_ocr,
)
import numpy as np


def test_detects_phone_number_in_ocr_text():
    assert "phone" in _contact_categories("Call me at +91 98765 43210")


def test_detects_email_and_link_in_qr_payload():
    findings = _contact_categories("mailto:casting@example.com https://example.com")
    assert {"email", "link"}.issubset(findings)


def test_detects_social_handle_and_contact_card():
    findings = _contact_categories("Instagram @artist_name BEGIN:VCARD TEL:9876543210")
    assert {"social_handle", "contact_card", "phone"}.issubset(findings)


def test_detects_mecard_contact_card_payload():
    assert "contact_card" in _contact_categories("MECARD:N:Artist;TEL:9876543210;")


def test_allows_ordinary_portfolio_caption():
    assert _contact_categories("Classical dance performance, stage rehearsal, 2026") == set()


def test_uses_hindi_and_english_when_available(monkeypatch):
    monkeypatch.setattr("app.image_safety.pytesseract.get_languages", lambda config="": ["eng", "hin"])
    assert _available_ocr_languages() == "eng+hin"


def test_falls_back_to_english_when_hindi_data_is_not_installed(monkeypatch):
    monkeypatch.setattr("app.image_safety.pytesseract.get_languages", lambda config="": ["eng"])
    assert _available_ocr_languages() == "eng"


def test_ocr_resize_caps_large_image_dimension():
    image = np.zeros((3000, 4000, 3), dtype=np.uint8)
    resized = _resize_for_ocr(image)
    assert max(resized.shape[:2]) == 2200
    assert resized.shape[0] < image.shape[0]
    assert resized.shape[1] < image.shape[1]
