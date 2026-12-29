"""Provider-independent recommendation engine for JARVIS ENTERTAINMENT.

This deterministic first release runs without paid AI APIs. A hosted LLM or the
shared JARVIS AI brain can be plugged in behind these functions later.
"""
import re
import unicodedata
from difflib import SequenceMatcher


_STOP_WORDS = {
    "and", "for", "the", "with", "from", "role", "artist", "project",
    "casting", "looking", "needed", "need", "work", "available",
}


def _norm(value: str | None) -> str:
    return " ".join((value or "").lower().strip().split())


def _meaningful_tokens(value: str | None) -> set[str]:
    """Tokenize Unicode words, retaining combining marks used by Indic scripts."""
    tokens: set[str] = set()
    current: list[str] = []

    def flush() -> None:
        if current:
            token = "".join(current)
            if len(token) > 2 and token not in _STOP_WORDS:
                tokens.add(token)
            current.clear()

    for char in _norm(value):
        if char.isalnum() or unicodedata.category(char).startswith("M"):
            current.append(char)
        else:
            flush()
    flush()
    return tokens


def score_artist_for_project(*, artist_category: str | None, artist_city: str | None,
                             portfolio_count: int, project_category: str,
                             project_city: str, project_text: str = "",
                             artist_skills: str | None = None,
                             artist_languages: str | None = None) -> tuple[int, list[str]]:
    score = 0
    reasons: list[str] = []
    category = _norm(artist_category)
    wanted = _norm(project_category)
    if category and wanted:
        similarity = SequenceMatcher(None, category, wanted).ratio()
        if category == wanted or category in wanted or wanted in category:
            score += 60
            reasons.append("Artist category matches the casting category.")
        elif similarity >= 0.65:
            score += 35
            reasons.append("Artist category is closely related to the casting.")

    # A small, capped bonus checks whether the casting brief itself mentions
    # the artist's category. It is explainable and does not inspect sensitive traits.
    category_tokens = _meaningful_tokens(category)
    brief_tokens = _meaningful_tokens(project_text)
    if category_tokens and category_tokens.intersection(brief_tokens):
        score += 10
        reasons.append("Casting brief includes keywords related to the artist category.")

    city = _norm(artist_city)
    target_city = _norm(project_city)
    if city and target_city and city == target_city:
        score += 20
        reasons.append("Artist and project are in the same city.")
    elif city and target_city:
        score += 5
        reasons.append("Different city; travel may be needed.")
    if portfolio_count:
        score += min(20, portfolio_count * 5)
        reasons.append("Portfolio work is available for review.")
    else:
        reasons.append("Adding portfolio samples may improve the profile.")

    # Optional skills and language evidence improves relevance without using
    # protected traits, image analysis, or opaque model-generated rankings.
    skill_tokens = _meaningful_tokens(artist_skills)
    project_tokens = _meaningful_tokens(project_text)
    matched_skills = sorted(skill_tokens.intersection(project_tokens))
    if matched_skills:
        score += min(15, len(matched_skills) * 5)
        reasons.append("Relevant listed skills: " + ", ".join(matched_skills[:5]) + ".")

    language_tokens = _meaningful_tokens(artist_languages)
    matched_languages = sorted(language_tokens.intersection(project_tokens))
    if matched_languages:
        score += min(10, len(matched_languages) * 5)
        reasons.append("Casting brief mentions listed language(s): " + ", ".join(matched_languages[:3]) + ".")

    return min(100, score), reasons


def profile_coaching(*, role: str, category: str | None, city: str | None,
                     portfolio_count: int, organization_name: str | None = None) -> list[str]:
    tips: list[str] = []
    if role == "artist":
        if not category:
            tips.append("Add your main artist category so casting teams can find you.")
        if not city:
            tips.append("Add your current city to improve local casting matches.")
        if portfolio_count == 0:
            tips.append("Upload at least one strong, recent portfolio sample or showreel.")
        elif portfolio_count < 3:
            tips.append("Add more varied portfolio samples that show your range.")
        tips.append("Use clear titles and short, truthful descriptions for every portfolio item.")
        tips.append("Keep your audition clips well-lit, clearly framed, and free of background noise.")
    else:
        if not organization_name:
            tips.append("Complete your organization name to build hirer trust.")
        tips.append("Write casting briefs with role responsibilities, relevant skills, location, compensation, and audition expectations.")
        tips.append("Keep selection criteria job-related and review every recommendation yourself.")
    if not tips:
        tips.append("Your basic profile looks complete. Keep your details and portfolio up to date.")
    return tips
