"""Provider-independent recommendation and coaching helpers for JARVIS ENTERTAINMENT.

These explainable helpers run locally and do not require an external AI provider.
"""
import re
from difflib import SequenceMatcher


_STOP_WORDS = {
    "and", "for", "the", "with", "from", "role", "artist", "project",
    "casting", "looking", "needed", "need", "work", "available",
}


def _norm(value: str | None) -> str:
    return " ".join((value or "").lower().strip().split())


def _meaningful_tokens(value: str | None) -> set[str]:
    return {
        token for token in re.findall(r"[a-z0-9]+", _norm(value))
        if len(token) > 2 and token not in _STOP_WORDS
    }


def score_artist_for_project(*, artist_category: str | None, artist_city: str | None,
                             portfolio_count: int, project_category: str,
                             project_city: str, project_text: str = "") -> tuple[int, list[str]]:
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
    return min(100, score), reasons


def profile_coaching(*, role: str, category: str | None, city: str | None,
                     portfolio_count: int, organization_name: str | None = None,
                     experience_years: int = 0, skills: str | None = None,
                     bio: str | None = None, languages: str | None = None) -> list[str]:
    tips: list[str] = []
    if role == "artist":
        if not category:
            tips.append("Add your main artist category so casting teams can find you.")
        if not city:
            tips.append("Add your current city to improve local casting matches.")
        if experience_years <= 0:
            tips.append("Add your relevant experience level; do not exaggerate credits.")
        if not skills or not skills.strip():
            tips.append("List your strongest role-related skills using specific, searchable terms.")
        if not bio or not bio.strip():
            tips.append("Write a short, factual bio focused on your work, training, and relevant experience.")
        if not languages or not languages.strip():
            tips.append("Add the languages you can confidently perform or communicate in.")
        if portfolio_count == 0:
            tips.append("Upload at least one strong, recent portfolio sample or showreel.")
        elif portfolio_count < 3:
            tips.append("Add more varied portfolio samples that show your range.")
        tips.append("Use clear titles and short, truthful descriptions for every portfolio item.")
        tips.append("Keep audition clips well-lit, clearly framed, and free of background noise.")
    else:
        if not organization_name:
            tips.append("Complete your organization name to build hirer trust.")
        tips.append("Write casting briefs with role requirements, skills, location, compensation, and audition expectations.")
        tips.append("Keep selection criteria job-related and review every recommendation yourself.")
    if not tips:
        tips.append("Your basic profile looks complete. Keep your details and portfolio up to date.")
    return tips


def profile_completion(*, category: str | None, city: str | None,
                       experience_years: int, skills: str | None,
                       bio: str | None, languages: str | None,
                       portfolio_count: int) -> dict:
    """Return transparent artist-profile completeness, not a talent or hiring score."""
    checks = [
        ("Artist category", bool(category and category.strip()), 15),
        ("Current city", bool(city and city.strip()), 10),
        ("Experience", experience_years > 0, 10),
        ("Skills", bool(skills and skills.strip()), 15),
        ("Bio", bool(bio and bio.strip()), 15),
        ("Languages", bool(languages and languages.strip()), 10),
        ("Public portfolio", portfolio_count > 0, 25),
    ]
    sections = [
        {"name": name, "complete": complete, "weight": weight}
        for name, complete, weight in checks
    ]
    return {
        "completion_percent": sum(weight for _, complete, weight in checks if complete),
        "sections": sections,
        "notice": "Profile completeness is a setup guide only; it is not a talent, quality, or hiring score.",
    }


def audition_preparation(*, category: str | None, brief: str | None,
                         audition_format: str, duration_minutes: int) -> dict:
    """Create a local, rule-based audition preparation plan without judging the artist."""
    category_text = (category or "your performance category").strip()[:80]
    brief_text = (brief or "").lower()
    focus = []
    if any(word in brief_text for word in ("monologue", "dialogue", "scene", "script")):
        focus.append("Read the script for objective, relationship, and emotional turning points; mark pauses and key beats.")
    if any(word in brief_text for word in ("song", "sing", "vocal")) or "sing" in category_text.lower():
        focus.append("Warm up gently, confirm the key and tempo, and rehearse the opening and ending.")
    if any(word in brief_text for word in ("dance", "choreography")) or "danc" in category_text.lower():
        focus.append("Break choreography into short sections, practise transitions slowly, then run it at performance tempo.")
    if any(word in brief_text for word in ("improv", "improvisation")):
        focus.append("Practise accepting the prompt, making a clear choice, and responding naturally rather than forcing a punchline.")
    if not focus:
        focus.append(f"Choose one clear performance objective for the {category_text} audition and practise it in a focused run-through.")

    minutes = max(1, min(int(duration_minutes), 30))
    if minutes < 3:
        warmup, practice, review = 0, minutes, 0
    else:
        warmup = max(1, round(minutes * 0.2))
        practice = max(1, round(minutes * 0.6))
        review = max(0, minutes - warmup - practice)
        if review == 0:
            practice = minutes - warmup
    checklist = [
        "Confirm the audition brief, required material, duration, deadline, and submission format.",
        "Prepare the requested material and rehearse the opening and closing.",
        "Check that your performance fits the time limit.",
        "Prepare a short introduction using only accurate, relevant experience.",
    ]
    if audition_format == "online":
        checklist.extend([
            "Test internet, camera framing, microphone, lighting, and the recording or meeting link.",
            "Record a short technical test and check that speech or music is clearly audible.",
        ])
    else:
        checklist.extend([
            "Confirm venue, arrival time, travel plan, and any permitted materials.",
            "Carry only the requested documents, props, or portfolio items.",
        ])
    return {
        "engine": "jarvis-local-audition-coach-v1",
        "category": category_text,
        "format": audition_format,
        "practice_plan": [
            {"stage": stage, "minutes": value}
            for stage, value in (
                ("Warm-up and brief review", warmup),
                ("Focused rehearsal", practice),
                ("Review and final check", review),
            )
            if value > 0
        ],
        "focus_tips": focus,
        "checklist": checklist,
        "notice": "Preparation guidance only. It does not score appearance, voice, identity, or predict casting outcomes. Your audition brief is processed locally and is not sent to an external AI provider.",
    }
