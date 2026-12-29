# JARVIS ENTERTAINMENT

An India-focused artist, talent discovery, and casting marketplace.

## Product vision

JARVIS ENTERTAINMENT connects artists and creative professionals with people and organizations looking to hire talent for films, television, advertising, music videos, events, and digital content.

## User roles

- **Artists:** actors, models, singers, dancers, anchors, voice-over artists, influencers, junior artists, makeup artists, photographers, and other creative professionals.
- **Hirers:** producers, directors, casting directors, production houses, advertising agencies, brands, music companies, and event organizers.

## Planned MVP features

1. Artist registration and profiles
2. Portfolio photos, showreels, and audition media
3. Casting calls and project listings
4. Search and filters for talent discovery
5. Applications and shortlist management
6. Secure in-app messaging
7. Profile and hirer verification
8. Report, block, and anti-scam safeguards

## Technology direction

- **Frontend:** Flutter (Android and iOS)
- **Backend/API:** Python + FastAPI
- **Database:** PostgreSQL
- **API style:** REST initially; real-time features can use WebSockets when needed.
- **Media storage:** To be selected after comparing cost, security, and scale.

## Planned repository structure

```text
jarvis-entertainment/
├── mobile/       # Flutter application
├── backend/      # FastAPI service
├── docs/         # Product and technical documentation
└── README.md
```

## Development principles

- This is a standalone project, separate from JARVIS ULTRA AI and JARVIS EVENT.
- Build in small, testable steps.
- Protect user data with secure authentication, authorization, validation, rate limits, and audit logging.
- Do not enable paid infrastructure without reviewing costs and getting approval.

## Project status

Planning and repository setup. The MVP scope and architecture will be refined before implementation.


## AI features (initial release)

The app includes a provider-independent, local AI-assistance layer:
- Artist casting recommendations using category, city, and public portfolio completeness.
- Hirer-side artist match scores for applicants to an owned casting project.
- Profile coaching tips for artists and hirers.
- Explicit human review: scores are suggestions, never automatic hiring or rejection decisions.

Current engine: `backend/app/ai_engine.py` (`jarvis-local-match-v1`, `jarvis-local-coach-v1`). It is deterministic and runs without paid API credentials. It is an initial recommendation engine, not a generative LLM or a face/audition identity evaluator. The API is isolated in `backend/app/routes_ai.py` so it can later be connected to the shared JARVIS AI brain or a selected model provider without changing the mobile UI contract.

Authenticated endpoints:
- `GET /api/v1/ai/profile-coach`
- `GET /api/v1/ai/recommendations` (artist)
- `GET /api/v1/ai/projects/{project_id}/matches` (hirer; own project only)
