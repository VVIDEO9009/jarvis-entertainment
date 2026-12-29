# JARVIS ENTERTAINMENT Backend

FastAPI API for the artist and casting marketplace.

## Local development

1. Create and activate a Python virtual environment.
2. Install dependencies:

```bash
pip install -r requirements.txt
```

3. Configure a strong JWT secret (required for registration/login token issuance):

```bash
export JWT_SECRET="replace-with-a-long-random-secret"
# After creating an ordinary account, allowlist its numeric user ID for admin access:
export ADMIN_USER_IDS="1"
```

4. Optional: set `DATABASE_URL` to a PostgreSQL connection string. If omitted, local development uses SQLite:

```bash
export DATABASE_URL="postgresql+psycopg://USER:PASSWORD@HOST:5432/DBNAME"
```

5. Start the server from the `backend` directory:

```bash
uvicorn app.main:app --reload
```

Interactive API documentation: `/docs`.

## Authentication endpoints

- `POST /api/v1/auth/register/artist`
- `POST /api/v1/auth/register/hirer`
- `POST /api/v1/auth/login`
- `POST /api/v1/auth/verify-email` — verifies a six-digit, time-limited code and returns the JWT.
- `POST /api/v1/auth/resend-verification` — safely requests a replacement code.
- `POST /api/v1/auth/request-password-reset` — requests a time-limited password reset code.
- `POST /api/v1/auth/reset-password` — sets a new password after code verification and revokes older JWT sessions.

New registrations remain inactive for authentication until their email is verified. Existing accounts are preserved as verified by the additive migration. Email verification codes are stored only as HMAC digests, expire after 10 minutes, allow at most five incorrect attempts, and have a 60-second resend cooldown. Password reset codes are also HMAC-protected, expire after 15 minutes, allow at most five incorrect attempts, and use the same resend/IP request limits. A successful password reset increments the account token version, invalidating all previously issued access tokens.

Configure SMTP delivery in the backend environment before enabling public registration:

```bash
export SMTP_HOST="smtp.example.com"
export SMTP_PORT="587"
export SMTP_USERNAME="your-smtp-user"
export SMTP_PASSWORD="your-smtp-password"
export SMTP_FROM_EMAIL="no-reply@example.com"
export SMTP_STARTTLS="true"
export SMTP_USE_SSL="false"
```

Use a provider-issued SMTP credential, not a personal mailbox password. For implicit TLS on port 465, set `SMTP_USE_SSL=true` and `SMTP_STARTTLS=false`. The API does not expose OTP values in responses or logs. If email delivery is unavailable after registration, configure SMTP and use the resend endpoint.

Passwords are stored as Argon2 hashes, never as plaintext. Login returns a short-lived JWT access token only after email verification. Keep `JWT_SECRET` private and use HTTPS in deployed environments.

## Artist portfolio

- `POST /api/v1/portfolio/upload` — authenticated artist image upload (multipart field: `file`).
- `GET /api/v1/portfolio/uploads/{upload_id}` — authenticated image retrieval; the owner can view their own upload, and hirers can view it only while it is attached to a public portfolio item.
- `GET /api/v1/portfolio/public` — list public portfolio entries for authenticated hirers; supports optional `q` (artist name), `category`, `city`, `offset`, and `limit` query parameters (maximum 100 entries per page).
- `GET /api/v1/portfolio`, `POST /api/v1/portfolio`, `PUT /api/v1/portfolio/{item_id}`, `DELETE /api/v1/portfolio/{item_id}`.

## Casting projects

- `POST /api/v1/casting-projects` — hirer creates a project.
- `GET /api/v1/casting-projects/mine` — hirer lists only their own projects.
- `GET /api/v1/casting-projects/open` — authenticated artists browse open projects; optional `q`, `category`, `city`, `offset`, and `limit` filters. Search tokenizes multi-word queries and requires each meaningful term to appear in at least one of the title, category, city, description, or audition details; title matches receive the strongest relevance weight. This is deterministic text search, not an external AI call.
- `PUT /api/v1/casting-projects/{project_id}` — owning hirer edits a project.
- `PATCH /api/v1/casting-projects/{project_id}/close` — owning hirer closes a project.
- `POST /api/v1/casting-projects/{project_id}/applications` — artist applies with a short introduction; one application per artist per project.
- `GET /api/v1/casting-projects/my-applications` — artist lists their own applications.
- `GET /api/v1/casting-projects/{project_id}/applications` — owning hirer views applicants and their application messages.
- `PATCH /api/v1/casting-projects/{project_id}/applications/{application_id}` — owning hirer sets an application to `shortlisted`, `rejected`, or `selected`.
- `GET /api/v1/casting-projects/my-applications` — artist sees each application with project details and its current status.

Casting project responses intentionally omit hirer email and phone. Only active hirers' open projects appear in artist browsing. Project-scoped communication is available only to the artist who applied and the hirer who owns that casting project. It does not provide global direct messages. Message endpoints: `GET /api/v1/casting-applications/{application_id}/messages` and `POST /api/v1/casting-applications/{application_id}/messages` (JSON body: `{\"body\": \"...\"}`). The first-layer text filter blocks common phone-number, email, URL, and social/contact-handle patterns. This filter is not foolproof; image/video OCR, QR-code detection, stronger moderation, reporting, rate limits, and admin enforcement are still required before production.

Uploads currently accept verified JPEG, PNG, and WEBP images only, with an 8 MB limit. The server detects the actual image format instead of trusting the filename or client MIME type. Files use random storage names and are stored in a private local directory outside static/public serving. The returned media URL requires the artist's Bearer token; it is not a public share link.

This is a development-only local storage implementation. Before production, move storage behind a private object-storage adapter, add authenticated access or short-lived signed URLs, upload rate limits, quotas, malware/content scanning as appropriate, retention/deletion policies, database migrations, and security tests. Back up uploaded files securely. Do not put private uploads in Git or serve the folder as static content.

## Important before production

This is an initial development implementation, not a production-ready system. Email verification and login throttling, monitoring, secure admin provisioning, and additional security validation remain part of production readiness.

A current-schema Alembic baseline is available for a **brand-new, empty database only**. From the `backend` directory, configure `DATABASE_URL` and run:

```bash
alembic upgrade head
```

The baseline refuses to run when it detects existing application tables. It creates the current SQLAlchemy model schema and records the migration head. The follow-on revisions validate that the baseline contains the expected auth and notification objects.

For an existing database, do not run `alembic upgrade head` and do not use `alembic stamp` based only on the read-only schema audit. First take and verify a restorable backup, compare the complete schema (including types, nullability, defaults, indexes, constraints, foreign keys, and data assumptions), and prepare a database-specific adoption/migration plan. This repository does not automatically adopt legacy databases and does not run production migrations. `create_all` remains a local-development convenience; production startup must use `APP_ENV=production`.

Do not commit secrets or real user data.

### In-app notifications

Authenticated users can list their own notifications at `GET /api/v1/notifications`, read the unread count at `GET /api/v1/notifications/unread-count`, mark one item read at `POST /api/v1/notifications/{id}/read`, or mark all read at `POST /api/v1/notifications/read-all`. Notifications are generated for new casting applications, application status changes, auditions, and casting messages. Every query is scoped to the authenticated user.

The backend also supports optional Firebase Cloud Messaging (FCM) HTTP v1 delivery. Device tokens are registered at `POST /api/v1/push/devices` and deactivated at `DELETE /api/v1/push/devices`. For new casting applications, application status changes, auditions, casting messages, completion confirmations, and review notifications, push delivery is scheduled as a best-effort background task after the notification transaction commits. Invalid/unregistered FCM tokens are deactivated automatically. Push failures never roll back or hide the in-app notification.

Push is disabled unless both backend runtime variables are configured:
- `FCM_PROJECT_ID` — Firebase project ID.
- `FCM_SERVICE_ACCOUNT_JSON` — service-account JSON supplied through the hosting platform's encrypted secret manager.

Never commit the service-account JSON, put it in the mobile app, or paste it into chat. The mobile client also needs the correct Firebase platform configuration for Android/iOS and the appropriate iOS APNs setup. Without credentials or platform configuration, push registration/delivery is best-effort and the in-app inbox continues to work. This repository change does not configure live Firebase credentials or enable production delivery.

### Database migrations

A read-only schema presence audit is available before planning a migration. From the `backend` directory, run:

```bash
python -m app.schema_audit
```

The command compares expected model table/column names with the configured database and exits non-zero if required tables or columns are missing. It does not create, alter, or drop database objects. It does not compare types, defaults, indexes, constraints, foreign keys, or data, so a compatible result is only a preliminary check—not migration approval.

From the `backend` directory, install `requirements.txt`, then inspect the migration setup with `alembic heads` and `alembic history`. Before creating a baseline for an existing database, verify its actual schema and take a restorable backup. Review every autogenerated revision manually. Apply only reviewed revisions with `alembic upgrade head`; never stamp an existing database without confirming that its schema matches the migration history.

## Admin control panel APIs

Admin access is fail-closed and is configured only by the server operator using the comma-separated `ADMIN_USER_IDS` environment variable. Add the numeric ID of an already-created trusted account; there is no public admin registration or role-promotion endpoint. Keep this variable private and configure it only in the backend hosting environment.

- `GET /api/v1/admin/me` — confirms whether the authenticated account is allowlisted.
- `GET /api/v1/admin/overview` — summary counts for users, pending message reports, and pending photo verifications.
- `GET /api/v1/admin/message-reports?status=pending` — list reports (statuses: pending, reviewed, dismissed, all).
- `GET /api/v1/admin/risk-signals` — surfaces accounts with pending reports from at least two distinct reporters across at least two messages. This is a triage hint only; reports are unverified allegations and admins must review the underlying evidence. It never suspends, restricts, ranks, or rejects an account.
- `PATCH /api/v1/admin/message-reports/{report_id}` — review a pending report with JSON `{"decision":"reviewed"}` or `{"decision":"dismissed"}`.
- `GET /api/v1/photo-verification/admin/pending` and `PATCH /api/v1/photo-verification/admin/{verification_id}` — review photo verification requests.

Report review records a moderation decision; it does not automatically suspend a user or delete a message. Those consequential actions require a separate audited moderation workflow. Configure `ADMIN_USER_IDS` before using these endpoints; if unset, admin access is denied.


## Admin account moderation

- `GET /api/v1/admin/users?role=all&search=&limit=50&offset=0` — list artist and hirer accounts without exposing email or phone.
- `PATCH /api/v1/admin/users/{user_id}/status` — set `is_active` and provide a required reason (minimum 3 characters); every status change is recorded.
- `GET /api/v1/admin/account-actions` — view the account suspension/reactivation audit log.
- Only allowlisted admins can use these endpoints. Admin accounts cannot be changed through this workflow.


## Optional AI provider and Real AI Brain

JARVIS has a provider-independent local AI layer and an optional OpenAI-compatible Chat Completions provider. The local matching and coaching paths remain available when no external provider is configured.

### Backend configuration

Set these variables only in the backend hosting environment (or your local backend shell):

```bash
AI_API_BASE_URL="https://api.openai.com/v1"
AI_API_KEY="your-provider-issued-key"
AI_MODEL="your-enabled-model"
```

All three settings are required to activate the remote provider. The base URL must use HTTPS; plain HTTP is accepted only for localhost development. Requests use short connection/response timeouts and do not follow redirects. Missing settings, malformed responses, or provider errors return control to the local deterministic fallback.

Never place the API key in Flutter/mobile configuration, source control, client responses, or chat messages. Use the hosting platform's encrypted secret/environment-variable manager. Do not paste secrets into support conversations.

### AI capabilities

- `GET /api/v1/ai/recommendations` — explainable artist-to-open-project recommendations.
- `GET /api/v1/ai/projects/{project_id}/matches` — explainable artist matches for the owning hirer's project.
- `GET /api/v1/ai/profile-coach` — profile-completeness suggestions.
- `POST /api/v1/ai/casting-brief-coach` — helps a hirer improve a draft casting brief.
- `POST /api/v1/ai/audition-preparation` — gives an artist role understanding, practice ideas, performance tips, and a self-review checklist.

The matching engine is local and explainable; it uses job-relevant information such as category, keywords, city, and portfolio completeness. It does not use sensitive traits. Recommendations are suggestions, not hiring decisions.

### External AI consent and data handling

Remote AI processing is disabled by default for profile coaching, casting brief coaching, and audition preparation. The authenticated user must explicitly opt in for each applicable request. Without that opt-in, the app uses local guidance.

Profile coaching sends only limited profile-completeness facts (role, category, city, portfolio sample count, and whether an organization name is present). It does not send names, email, phone, photos, free-form biography, or messages. Casting and audition text is bounded and obvious email/phone patterns are redacted before provider submission. Treat this redaction as a protective filter, not a guarantee that every personal detail is removed; users should avoid including sensitive or unnecessary personal information in text they choose to submit.

Provider output is validated, bounded, and treated as untrusted. Provider failures or malformed output fall back locally. AI must not score, rank, pass/fail artists, predict selection, or make consequential hiring decisions.

Keep the API key in the hosting provider's secret/environment manager. Never commit it to Git or put it in the Flutter app.


## AI brain and matching

- `GET /api/v1/ai/status` — authenticated readiness check. It reports whether an external provider is configured without exposing credentials or model IDs.
- `GET /api/v1/ai/recommendations` — artist-side casting recommendations.
- `GET /api/v1/ai/projects/{project_id}/matches` — hirer-side matching for applicants on the hirer's own project.
- `GET /api/v1/ai/projects/{project_id}/discover-matches` — discover active artists who have not applied and whose profiles are public (private profiles are excluded).
- Match explanations use category, city, public portfolio completeness, explicitly listed artist skills, and language keywords from the casting brief. These are transparent suggestions, not hiring decisions.
- Optional external AI features remain opt-in per request. Configure `AI_API_KEY`, `AI_MODEL`, and optionally `AI_API_BASE_URL` in the hosting secret manager. Never commit or paste secrets into chat.

## Wallet foundation (payments disabled)

- `GET /api/v1/wallet` — current INR balance in integer paise.
- `GET /api/v1/wallet/transactions` — paginated ledger history.
- Wallet balances are derived from append-only ledger entries. The internal posting service enforces idempotency and rejects insufficient debits.
- Client-facing APIs cannot create credits or debits. Payment gateway collection, signed webhooks, refunds, and payouts are not active until provider credentials and business policies are approved.
- See `docs/WALLET_PAYMENT_REQUIREMENTS.md` for activation blockers and financial safety invariants.
