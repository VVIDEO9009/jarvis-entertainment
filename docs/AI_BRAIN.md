# JARVIS ENTERTAINMENT AI Brain

## Runtime layers

1. **Local matching engine** (`jarvis-local-match-v2`): explainable matching using artist category, city, public portfolio completeness, listed skills, and language keywords in the casting brief. It runs without an external API.
2. **Local coaching fallbacks**: profile, casting brief, and audition preparation guidance remain available when no provider is configured.
3. **Optional external model provider**: an OpenAI-compatible chat-completions endpoint can enhance profile coaching, casting brief drafting, and audition preparation. Calls are opt-in per request and use a bounded timeout with local fallback.

## Configure on the hosting platform only

Set these encrypted environment variables in the backend host's secret manager:

- `AI_API_KEY` — provider-issued secret.
- `AI_MODEL` — model identifier supported by the provider.
- `AI_API_BASE_URL` — optional; defaults to `https://api.openai.com/v1`. Non-HTTPS URLs are rejected except localhost for development.

Never put these values in Flutter, source control, logs, issue comments, or chat. Do not use a real secret in CI.

## Readiness check

Authenticated endpoint: `GET /api/v1/ai/status`.

It returns local readiness, whether an external provider appears configured, whether external calls require per-request opt-in, and supported capabilities. It does not return the API key, model name, or provider URL.

## Privacy and safety

- External calls remain disabled unless the user explicitly opts in for that request.
- Existing provider code sends only the fields required for the selected coaching task and strips obvious email/phone patterns from casting and audition text.
- Provider errors fall back to local guidance and are not exposed to the client.
- AI may assist preparation and discoverability; it must not score audition performance, predict selection, automatically reject applicants, or make hiring decisions.
- Hirer discovery matching excludes artists who have made their profile private. It does not expose phone numbers or email addresses.

## Still required for a production-grade brain

- Choose and configure a provider/model with an approved data-processing arrangement.
- Add provider-specific integration tests using mocked HTTP responses and strict JSON-schema validation for every model output.
- Add request budgets, per-user rate limits, observability without prompt/PII logging, and provider outage monitoring.
- Review retention, regional processing, and consent copy before enabling external AI for real users.
- Keep a human review path for every recommendation and generated draft.
