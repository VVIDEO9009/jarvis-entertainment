"""Optional OpenAI-compatible AI provider for safe, low-impact profile coaching.

No user data is sent unless AI_API_KEY and AI_MODEL are configured. Only
non-identifying, job-relevant profile completeness fields are transmitted.
Provider failures fall back to the deterministic local coach.
"""
import json
import os
from urllib.parse import urlparse

import httpx


def _provider_settings() -> tuple[str, str, str] | None:
    api_key = os.getenv("AI_API_KEY", "").strip()
    model = os.getenv("AI_MODEL", "").strip()
    base_url = os.getenv("AI_API_BASE_URL", "https://api.openai.com/v1").strip().rstrip("/")
    if not api_key or not model or not base_url:
        return None
    parsed = urlparse(base_url)
    local_host = parsed.hostname in {"localhost", "127.0.0.1", "::1"}
    if parsed.scheme != "https" and not local_host:
        return None
    if parsed.scheme not in {"http", "https"} or not parsed.netloc:
        return None
    return api_key, model, base_url


def ai_provider_is_configured() -> bool:
    return _provider_settings() is not None


def enhance_profile_coaching(
    *,
    role: str,
    category: str | None,
    city: str | None,
    portfolio_count: int,
    organization_name: str | None = None,
) -> list[str] | None:
    """Return concise AI tips, or None when the optional provider is unavailable."""
    settings = _provider_settings()
    if settings is None:
        return None
    api_key, model, base_url = settings

    # Deliberately omit names, email, phone, photos, free-form bio, and messages.
    profile_facts = {
        "account_role": role if role in {"artist", "hirer"} else "artist",
        "artist_category": (category or "")[:80],
        "city": (city or "")[:100],
        "public_portfolio_sample_count": max(0, min(int(portfolio_count), 1000)),
        "organization_name_present": bool((organization_name or "").strip()),
    }
    payload = {
        "model": model,
        "temperature": 0.2,
        "max_tokens": 350,
        "response_format": {"type": "json_object"},
        "messages": [
            {
                "role": "system",
                "content": (
                    "You are JARVIS ENTERTAINMENT's profile coach. Give practical, "
                    "truthful, inclusive suggestions that help an artist or hirer "
                    "present a professional casting profile. Never infer protected "
                    "traits, appearance, age, gender, religion, caste, or other "
                    "sensitive attributes. Do not make hiring decisions. Return "
                    'strict JSON only: {"tips":["..."]}. Give 3 to 5 short tips, '
                    "each under 180 characters. Do not request contact details."
                ),
            },
            {
                "role": "user",
                "content": json.dumps(profile_facts, ensure_ascii=True),
            },
        ],
    }
    try:
        response = httpx.post(
            f"{base_url}/chat/completions",
            headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"},
            json=payload,
            timeout=httpx.Timeout(8.0, connect=3.0),
            follow_redirects=False,
        )
        response.raise_for_status()
        body = response.json()
        raw = body["choices"][0]["message"]["content"]
        parsed = json.loads(raw) if isinstance(raw, str) else raw
        tips = parsed.get("tips") if isinstance(parsed, dict) else None
        if not isinstance(tips, list):
            return None
        clean = []
        for tip in tips:
            if isinstance(tip, str):
                value = " ".join(tip.split()).strip()
                if value and len(value) <= 180:
                    clean.append(value)
            if len(clean) == 5:
                break
        return clean if clean else None
    except (httpx.HTTPError, ValueError, KeyError, TypeError, IndexError):
        # Never expose provider errors, response bodies, or credentials to clients.
        return None
