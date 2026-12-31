from app.ai_engine import profile_coaching, score_artist_for_project


def test_artist_match_rewards_category_city_and_portfolio():
    score, reasons = score_artist_for_project(
        artist_category="Actor",
        artist_city="Ayodhya",
        portfolio_count=3,
        project_category="Actor",
        project_city="Ayodhya",
    )
    assert score == 95
    assert any("category matches" in reason for reason in reasons)


def test_artist_match_handles_missing_profile_fields():
    score, reasons = score_artist_for_project(
        artist_category=None,
        artist_city=None,
        portfolio_count=0,
        project_category="Singer",
        project_city="Lucknow",
    )
    assert score == 0
    assert any("portfolio" in reason.lower() for reason in reasons)


def test_artist_match_uses_casting_brief_keywords():
    score, reasons = score_artist_for_project(
        artist_category="Actor",
        artist_city="Ayodhya",
        portfolio_count=0,
        project_category="Performer",
        project_city="Lucknow",
        project_text="Seeking an actor for a short film role.",
    )
    assert score == 15
    assert any("brief includes keywords" in reason for reason in reasons)


def test_unrelated_casting_brief_does_not_add_keyword_bonus():
    score, reasons = score_artist_for_project(
        artist_category="Singer",
        artist_city="Ayodhya",
        portfolio_count=0,
        project_category="Singer",
        project_city="Lucknow",
        project_text="Seeking a dancer for a stage performance.",
    )
    assert score == 65
    assert not any("brief includes keywords" in reason for reason in reasons)


def test_artist_profile_coach_suggests_missing_category_city_and_portfolio():
    tips = profile_coaching(
        role="artist", category=None, city=None, portfolio_count=0
    )
    assert any("category" in tip.lower() for tip in tips)
    assert any("city" in tip.lower() for tip in tips)
    assert any("portfolio" in tip.lower() for tip in tips)


def test_hirer_coach_suggests_organization_completion():
    tips = profile_coaching(
        role="hirer", category=None, city=None,
        portfolio_count=0, organization_name=None,
    )
    assert any("organization name" in tip.lower() for tip in tips)


def test_artist_match_caps_portfolio_bonus_and_total_score():
    score, reasons = score_artist_for_project(
        artist_category="Actor",
        artist_city="Ayodhya",
        portfolio_count=100,
        project_category="Actor",
        project_city="Ayodhya",
        project_text="Actor casting",
    )
    assert score == 100
    assert any("portfolio" in reason.lower() for reason in reasons)


def test_artist_match_does_not_award_location_match_for_blank_city():
    score, reasons = score_artist_for_project(
        artist_category="Actor",
        artist_city="",
        portfolio_count=0,
        project_category="Actor",
        project_city="Ayodhya",
    )
    assert score == 60
    assert not any("same city" in reason.lower() for reason in reasons)


def test_artist_profile_coach_uses_only_actionable_missing_profile_fields():
    tips = profile_coaching(
        role="artist",
        category="Actor",
        city="Ayodhya",
        portfolio_count=1,
        experience_years=0,
        skills=" ",
        bio=None,
        languages="Hindi",
    )
    assert any("experience" in tip.lower() for tip in tips)
    assert any("skills" in tip.lower() for tip in tips)
    assert any("bio" in tip.lower() for tip in tips)
    assert not any("add your current city" in tip.lower() for tip in tips)
