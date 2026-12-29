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
- **Media storage:** Private filesystem storage for development; production should mount a persistent disk and set `UPLOAD_STORAGE_DIR` to its mount path. Object storage remains a future scale option after cost/security review.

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

Active implementation. The repository contains Flutter Android/iOS clients, a FastAPI backend, artist/hirer profiles, portfolio uploads, casting projects and applications, messaging, moderation, ratings/reviews, in-app notifications, and optional AI recommendations/profile coaching. Push notification delivery and client integration are in progress. Open draft pull requests are not considered merged or production-ready.


## AI features (initial release)

The app includes a provider-independent, local AI-assistance layer:
- Artist casting recommendations using category, city, and public portfolio completeness.
- Hirer-side artist match scores for applicants to an owned casting project.
- Profile coaching tips for artists and hirers.
- Explicit human review: scores are suggestions, never automatic hiring or rejection decisions.

Current engine: `backend/app/ai_engine.py` (`jarvis-local-match-v2`, `jarvis-local-coach-v1`). Matching uses explainable category, city, public portfolio, explicitly listed skills, and language-keyword signals. It is deterministic and runs without paid API credentials. It is an initial recommendation engine, not a generative LLM or a face/audition identity evaluator. The API is isolated in `backend/app/routes_ai.py` so it can later be connected to the shared JARVIS AI brain or a selected model provider without changing the mobile UI contract.

Authenticated endpoints:
- `GET /api/v1/ai/status` — safe readiness status; never exposes provider secrets.
- `GET /api/v1/ai/profile-coach`
- `GET /api/v1/ai/recommendations` (artist)
- `GET /api/v1/ai/projects/{project_id}/matches` (hirer; own project only)


## Database schema and production startup

- Local development and tests may use SQLAlchemy `create_all()` at startup.
- Set `APP_ENV=production` (or `prod`) on production hosts. In this mode the API will **not** create or alter tables during startup.
- Production schema changes must be reviewed and applied as explicit Alembic migrations during a controlled release.
- A current-schema Alembic baseline is available for brand-new, empty databases. It refuses to run if it detects existing application tables. Existing databases require a restorable backup and a separately reviewed schema/data adoption plan; the read-only schema audit is only a preliminary table/column check and does not authorize `stamp` or migration. No production database migration is run by this repository change.

## Persistent media storage

The backend reads `UPLOAD_STORAGE_DIR` to choose the private upload directory. For local development it defaults to `backend/private_uploads`. On a production host, mount a persistent disk and set `UPLOAD_STORAGE_DIR` to that mount path (for example, `/var/data/jarvis-uploads`). Keep this directory private; uploaded media is served only through authenticated API authorization. Do not point this variable at a public web root. No persistent disk has been provisioned and no production service has been changed by this code update.


## Wallet foundation

The backend now includes an INR wallet account and append-only ledger using integer paise, idempotent ledger posting, insufficient-balance protection, and authenticated read-only balance/history endpoints. Live payment collection, wallet credits from gateways, refunds, and payouts remain disabled until a payment provider and financial policies are approved. See `docs/WALLET_PAYMENT_REQUIREMENTS.md`.
