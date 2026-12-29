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
    assert any("role responsibilities" in tip.lower() for tip in tips)
    assert all("age range" not in tip.lower() for tip in tips)



def test_artist_match_rewards_relevant_listed_skills_and_languages():
    score, reasons = score_artist_for_project(
        artist_category="Performer",
        artist_city="Lucknow",
        portfolio_count=0,
        project_category="Performer",
        project_city="Delhi",
        project_text="Seeking a dancer fluent in Hindi and classical dance for a stage show.",
        artist_skills="Classical dance, choreography",
        artist_languages="Hindi, English",
    )
    assert score == 80
    assert any("Relevant listed skills" in reason for reason in reasons)
    assert any("listed language" in reason for reason in reasons)


def test_artist_match_does_not_reward_unmentioned_skills_or_languages():
    score, reasons = score_artist_for_project(
        artist_category=None,
        artist_city=None,
        portfolio_count=0,
        project_category="Actor",
        project_city="Mumbai",
        project_text="Seeking an actor for a short film.",
        artist_skills="Cooking, accounting",
        artist_languages="French",
    )
    assert score == 0
    assert not any("Relevant listed skills" in reason for reason in reasons)
    assert not any("listed language" in reason for reason in reasons)



def test_artist_match_supports_unicode_language_names():
    score, reasons = score_artist_for_project(
        artist_category="Actor",
        artist_city="Ayodhya",
        portfolio_count=0,
        project_category="Actor",
        project_city="Ayodhya",
        project_text="हिंदी भाषा में अभिनय करने वाला कलाकार चाहिए।",
        artist_skills="अभिनय",
        artist_languages="हिंदी, अंग्रेज़ी",
    )
    assert score >= 85
    assert any("listed language" in reason for reason in reasons)
