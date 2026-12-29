from app.image_safety import _contact_categories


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
