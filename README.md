# JARVIS ENTERTAINMENT

An India-focused artist, talent discovery, and casting marketplace connecting creative professionals with people and organizations hiring talent for films, television, advertising, music videos, events, and digital content.

## User roles

- **Artists:** actors, models, singers, dancers, anchors, voice-over artists, influencers, junior artists, makeup artists, photographers, and other creative professionals.
- **Hirers:** producers, directors, casting directors, production houses, advertising agencies, brands, music companies, and event organizers.

## Technology

- **Mobile:** Flutter for Android and iOS.
- **Backend/API:** Python + FastAPI.
- **Database:** SQLAlchemy with SQLite for local development and PostgreSQL support.
- **Migrations:** Alembic.
- **Push delivery:** durable database outbox and a separately run FCM worker.

## Implemented application foundations

The repository currently contains working foundations for:
- Artist and hirer registration, email/password login, token-based sessions, and role-aware dashboards.
- Artist profiles, portfolio uploads, casting-project discovery, applications, shortlisting, and project-scoped messaging.
- In-app notifications and durable push-delivery infrastructure with retry handling.
- Hirer organization verification, casting reports, mutual completion, ratings/reviews, and moderation workflows.
- Artist social/follow endpoints and profile-photo association.
- Admin allowlisting and moderation endpoints.
- INR wallet ledger, transaction history, and read-only mobile wallet screen.
- Android debug/release CI builds and an unsigned iOS CI build.

Email verification and password-reset codes are account-security flows, **not OTP login**. OTP-based login is not part of the product scope.

## Important capability boundaries

- **Push:** the outbox/worker implementation is present, but live FCM delivery requires operator-supplied Firebase configuration, secrets, and a separately deployed worker.
- **Wallet:** balance and transaction-history foundations are present. Add Money, withdrawals, payment-provider integration, and live money movement are not enabled.
- **Media:** the current private local-storage implementation is suitable for development; production requires a properly configured persistent/private storage service and operational policies.
- **iOS:** CI builds without code signing. Signing, App Store submission, and physical-device runtime testing are separate release tasks.
- **Production:** passing CI does not mean production infrastructure, secrets, migrations, monitoring, or deployment have been configured.

## Repository layout

```text
jarvis-entertainment/
├── mobile/       # Flutter Android/iOS application
├── backend/      # FastAPI service
├── docs/         # Product and technical documentation
└── .github/      # CI workflows
```

## Development principles

- This is a standalone project, separate from JARVIS ULTRA AI and JARVIS EVENT.
- Verify existing work before changing it; make small, testable changes.
- Protect user data with authentication, authorization, validation, rate limits, and audit logging.
- Keep secrets out of source control, prompts, logs, and commits. Use environment variables or secret managers.
- Do not enable paid infrastructure or production services without reviewing costs and obtaining approval.
- Do not merge pull requests or deploy production without explicit approval.

## Local development

See [mobile/README.md](mobile/README.md) for Flutter setup and API URL configuration, and [backend/README.md](backend/README.md) for backend setup, authentication, migrations, media, notifications, and admin configuration.

## Project status

This is an active development project, not yet declared production-ready. The CI pipeline validates backend tests, Flutter analysis, Android builds, and an unsigned iOS build. Remaining release work includes end-to-end validation, production-grade media storage and provider configuration, operational security/monitoring, and payment flows if/when approved. Track implementation and CI status in the repository's open pull requests and workflow runs.

## AI scope

A deterministic, local recommendation/coaching prototype exists in `backend/app/ai_engine.py` and is exposed through `backend/app/routes_ai.py`. It is not a generative LLM, face-identity system, or automatic hiring/rejection engine. Further AI Brain expansion is outside the current implementation batch.
