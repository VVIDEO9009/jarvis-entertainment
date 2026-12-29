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



def enhance_casting_matches(*, context: dict, candidates: list[dict]) -> list[dict] | None:
    """Optionally semantically rerank casting candidates with a configured AI provider.

    Only job-relevant, non-identifying fields are accepted. Candidate IDs are
    opaque request-local integers; names, contact details, photos, bios and
    messages must never be included. Returns validated scores/reasons or None.
    """
    settings = _provider_settings()
    if settings is None or not candidates:
        return None
    api_key, model, base_url = settings

    safe_context = {
        "casting_category": str(context.get("casting_category") or "")[:100],
        "casting_title": str(context.get("casting_title") or "")[:160],
        "casting_description": str(context.get("casting_description") or "")[:1200],
        "casting_city": str(context.get("casting_city") or "")[:100],
    }
    safe_candidates = []
    allowed_ids = set()
    for item in candidates[:50]:
        try:
            candidate_id = int(item["candidate_id"])
        except (KeyError, TypeError, ValueError):
            continue
        if candidate_id in allowed_ids:
            continue
        allowed_ids.add(candidate_id)
        safe_candidates.append({
            "candidate_id": candidate_id,
            "artist_category": str(item.get("artist_category") or "")[:100],
            "artist_city": str(item.get("artist_city") or "")[:100],
            "public_portfolio_sample_count": max(
                0, min(int(item.get("portfolio_count") or 0), 1000)
            ),
            "casting_title": str(item.get("casting_title") or "")[:160],
            "casting_category": str(item.get("casting_category") or "")[:100],
            "casting_city": str(item.get("casting_city") or "")[:100],
            "casting_description": str(item.get("casting_description") or "")[:1200],
        })
    if not safe_candidates:
        return None

    payload = {
        "model": model,
        "temperature": 0.1,
        "max_tokens": 1800,
        "response_format": {"type": "json_object"},
        "messages": [
            {
                "role": "system",
                "content": (
                    "You are JARVIS ENTERTAINMENT's casting relevance assistant. "
                    "Evaluate only job-relevant category/skills context, location "
                    "practicality and public portfolio availability. Never infer or "
                    "use protected or sensitive traits, appearance, age, gender, "
                    "religion, caste, disability, or personal identity. Do not make "
                    "hiring decisions and do not reject anyone. Return strict JSON "
                    "with a matches array; each item has candidate_id (integer), "
                    "score (integer 0-100), and reasons (1-3 short factual strings). "
                    "Only return supplied candidate IDs. Scores are advisory."
                ),
            },
            {
                "role": "user",
                "content": json.dumps(
                    {"casting_context": safe_context, "candidates": safe_candidates},
                    ensure_ascii=True,
                ),
            },
        ],
    }
    try:
        response = httpx.post(
            f"{base_url}/chat/completions",
            headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"},
            json=payload,
            timeout=httpx.Timeout(12.0, connect=3.0),
            follow_redirects=False,
        )
        response.raise_for_status()
        body = response.json()
        raw = body["choices"][0]["message"]["content"]
        parsed = json.loads(raw) if isinstance(raw, str) else raw
        matches = parsed.get("matches") if isinstance(parsed, dict) else None
        if not isinstance(matches, list):
            return None
        clean = []
        seen = set()
        for match in matches:
            if not isinstance(match, dict):
                continue
            try:
                candidate_id = int(match.get("candidate_id"))
                score = max(0, min(100, int(match.get("score"))))
            except (TypeError, ValueError):
                continue
            if candidate_id not in allowed_ids or candidate_id in seen:
                continue
            raw_reasons = match.get("reasons")
            reasons = []
            if isinstance(raw_reasons, list):
                for reason in raw_reasons:
                    if isinstance(reason, str):
                        value = " ".join(reason.split()).strip()
                        if value and len(value) <= 180:
                            reasons.append(value)
                    if len(reasons) == 3:
                        break
            if not reasons:
                reasons = ["AI relevance estimate; review the casting and profile yourself."]
            clean.append({
                "candidate_id": candidate_id,
                "score": score,
                "reasons": reasons,
            })
            seen.add(candidate_id)
        return clean if clean else None
    except (httpx.HTTPError, ValueError, KeyError, TypeError, IndexError):
        return None
