"""OCR and QR inspection for contact-detail leakage in uploaded portfolio images.

Requires Tesseract and its language data at the host level plus Python OpenCV/pytesseract.
The scanner returns categories only; it never logs or stores extracted text.
"""
import re
from io import BytesIO

import cv2
import numpy as np
import pytesseract
from PIL import Image

_URL = re.compile(r"(?i)(?:https?://|www\\.)\\S+|\\b(?:wa\\.me|t\\.me)/\\S+")
_EMAIL = re.compile(r"(?i)\\b[\\w.+-]+@[\\w.-]+\\.[a-z]{2,}\\b")
_PHONE = re.compile(r"(?<!\\w)(?:\\+?\\d[\\s().-]*){8,}(?!\\w)")
_SOCIAL = re.compile(r"(?i)\\b(?:instagram|insta|whatsapp|telegram|facebook|snapchat)\\b|(?<!\\w)@[a-z0-9_.]{3,}")
_VCARD = re.compile(r"(?i)(?:\\bBEGIN:VCARD\\b|\\bTEL\\s*[:=]|\\bEMAIL\\s*[:=]|\\bMECARD\\s*:)")
_OCR_MAX_DIMENSION = 2200


def _contact_categories(value: str) -> set[str]:
    found: set[str] = set()
    if _URL.search(value):
        found.add("link")
    if _EMAIL.search(value):
        found.add("email")
    if _PHONE.search(value):
        found.add("phone")
    if _SOCIAL.search(value):
        found.add("social_handle")
    if _VCARD.search(value):
        found.add("contact_card")
    return found


def _available_ocr_languages() -> str:
    """Prefer bilingual OCR when Hindi trained data is installed."""
    languages = set(pytesseract.get_languages(config=""))
    if "eng" not in languages:
        raise RuntimeError("English Tesseract language data is required.")
    return "eng+hin" if "hin" in languages else "eng"


def _resize_for_ocr(image: np.ndarray) -> np.ndarray:
    """Bound OCR CPU/memory cost without reducing QR scan input resolution."""
    height, width = image.shape[:2]
    largest = max(height, width)
    if largest <= _OCR_MAX_DIMENSION:
        return image
    scale = _OCR_MAX_DIMENSION / largest
    return cv2.resize(image, (max(1, int(width * scale)), max(1, int(height * scale))), interpolation=cv2.INTER_AREA)


def scan_image_for_contact_data(image_bytes: bytes) -> list[str]:
    """Return contact-data categories found by OCR or QR decoding.

    Raises RuntimeError when OCR/QR inspection cannot run. Uploads must fail closed
    rather than silently skip this security check.
    """
    try:
        pytesseract.get_tesseract_version()
        ocr_languages = _available_ocr_languages()
        with Image.open(BytesIO(image_bytes)) as source:
            rgb = source.convert("RGB")
            image = cv2.cvtColor(np.array(rgb), cv2.COLOR_RGB2BGR)
        detector = cv2.QRCodeDetector()
        decoded: list[str] = []
        try:
            ok, values, _points, _straight = detector.detectAndDecodeMulti(image)
            if ok and values:
                decoded.extend(value for value in values if value)
        except cv2.error:
            pass
        single, _points, _straight = detector.detectAndDecode(image)
        if single:
            decoded.append(single)

        ocr_image = _resize_for_ocr(image)
        ocr_text = pytesseract.image_to_string(
            ocr_image, lang=ocr_languages, config="--psm 11"
        )
    except Exception as exc:
        raise RuntimeError("Image contact scanner is unavailable.") from exc

    categories = _contact_categories(ocr_text)
    for payload in decoded:
        categories.update(_contact_categories(payload))
    return sorted(categories)
