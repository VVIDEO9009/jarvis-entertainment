# JARVIS ENTERTAINMENT Backend

FastAPI API for the artist and casting marketplace.

## Local development

1. Create and activate a Python virtual environment.
2. Install dependencies:

```bash
pip install -r requirements.txt
```

3. For local SQLite development only, opt in to automatic table creation. Production and PostgreSQL deployments must leave this disabled and apply Alembic migrations:

```bash
export AUTO_CREATE_TABLES=true
```

4. Configure a strong JWT secret (required for registration/login token issuance):

```bash
export JWT_SECRET="replace-with-a-long-random-secret"
# After creating an ordinary account, allowlist its numeric user ID for admin access:
export ADMIN_USER_IDS="1"
```

5. Optional: set `DATABASE_URL` to a PostgreSQL connection string. If omitted, local development uses SQLite:

```bash
export DATABASE_URL="postgresql+psycopg://USER:PASSWORD@HOST:5432/DBNAME"
```

6. Before deploying a PostgreSQL schema change, run `alembic upgrade head` from the `backend` directory with the production `DATABASE_URL` configured. Keep `AUTO_CREATE_TABLES=false` (the default) in production; application startup does not modify the production schema.

7. Start the server from the `backend` directory:

```bash
uvicorn app.main:app --reload
```

Interactive API documentation: `/docs`.

## Durable push delivery worker

The FastAPI service starts a bounded background poller for the PostgreSQL push outbox by default. It processes up to 25 queued notifications per batch without blocking the event loop. Set `PUSH_WORKER_ENABLED=false` to disable it, or set `PUSH_WORKER_INTERVAL_SECONDS` (minimum 5 seconds) to adjust polling. Keep a single web-service instance unless the deployment is configured for multi-instance worker coordination; PostgreSQL row locking prevents duplicate claims across workers.

Set `FCM_PROJECT_ID` and `FCM_SERVICE_ACCOUNT_JSON` as encrypted Render environment variables to enable Firebase Cloud Messaging. The JSON value must be the complete Firebase service-account JSON and its `project_id` must match `FCM_PROJECT_ID`. Never commit this value or paste it into chat. Notifications disabled before FCM setup are automatically requeued when valid matching configuration becomes available.

## Production email and media prerequisites

Public registration and password-reset email delivery require provider-issued SMTP credentials (`SMTP_HOST`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `SMTP_FROM_EMAIL`, and TLS settings). These are external account credentials and must be entered directly into the hosting provider's secret environment settings; they cannot be generated safely by the repository.

Production media uses a private S3-compatible object-storage bucket (Cloudflare R2 is the recommended low-cost option). Render's free filesystem is ephemeral, so local media writes are automatically disabled on Render until object storage is configured. Bucket objects remain private; every read passes through the API's existing authentication and ownership/public-portfolio authorization checks. Never enable public bucket access or expose storage credentials to the mobile app.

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


## AI assistant and optional provider

The artist AI assistant provides local profile coaching, explainable casting recommendations, and rule-based audition preparation. The audition preparation endpoint is `POST /api/v1/ai/audition-prep`; it is available only to authenticated artist accounts, accepts a brief up to 1,200 characters, and limits practice plans to 1–30 minutes. It does not score talent or appearance and does not make hiring decisions.

External AI processing is optional and disabled unless both `AI_API_KEY` and `AI_MODEL` are configured. Even when configured, each matching request and the casting-brief coach must explicitly opt in with `use_external_ai=true`; both default to local-only. Only bounded casting labels, artist category/city, and public portfolio sample counts are sent. Names, contact details, biographies, photos, application messages, and free-form audition briefs are not sent. Provider errors or invalid responses fall back to the local explainable matching engine.

For a deployment, add `AI_API_KEY`, `AI_MODEL`, and optionally `AI_API_BASE_URL` as encrypted environment secrets/settings in the hosting provider. Never put real values in Git, source files, CI logs, or chat. The repository contains placeholders only; no production credential is included or activated. If the provider is not configured, the app continues to operate using local AI features.

## Artist portfolio

- `POST /api/v1/portfolio/upload` — authenticated artist or hirer image upload (multipart field: `file`; JPEG/PNG/WEBP, max 8 MB).
- `POST /api/v1/portfolio/upload-video` — authenticated artist video upload (multipart field: `file`; MP4/MOV/WebM signature-checked, max 100 MB).
- `GET /api/v1/portfolio/uploads/{upload_id}` — authenticated media retrieval; the owner can view their own upload, and hirers can view it only while it is attached to a public portfolio item. Supports HTTP byte-range responses (`206 Partial Content`) for video seeking/streaming.
- `GET /api/v1/portfolio/public` — list public portfolio entries for authenticated hirers; supports optional `q` (artist name), `category`, `city`, `offset`, and `limit` query parameters (maximum 100 entries per page).
- `GET /api/v1/portfolio`, `POST /api/v1/portfolio`, `PUT /api/v1/portfolio/{item_id}`, `DELETE /api/v1/portfolio/{item_id}`.

## Persistent private media storage

The backend supports a private S3-compatible object store. Cloudflare R2 Standard is recommended for the initial free-tier deployment. Create a **private** R2 bucket (do not enable public access), create an API token scoped only to that bucket with Object Read & Write permissions, and set these variables in Render's encrypted Environment page:

```text
MEDIA_STORAGE_BACKEND=s3
MEDIA_STORAGE_BUCKET=<private-bucket-name>
MEDIA_STORAGE_ENDPOINT_URL=https://<account-id>.r2.cloudflarestorage.com
MEDIA_STORAGE_REGION=auto
MEDIA_STORAGE_ACCESS_KEY_ID=<bucket-scoped-access-key>
MEDIA_STORAGE_SECRET_ACCESS_KEY=<bucket-scoped-secret>
MEDIA_STORAGE_PREFIX=jarvis-entertainment
```

R2 encrypts stored objects at rest, and the adapter keeps object URLs private, and reads objects only after the API authorization checks. Quarantined uploads are stored under a separate private prefix and promoted only after admin approval. On Render, local storage is read-only for compatibility and all new uploads fail closed until the S3 settings are complete. Local development can continue using `UPLOAD_STORAGE_DIR`.

Cloudflare R2's published Standard free tier currently includes 10 GB-month storage, 1 million Class A requests, 10 million Class B requests, and free egress per month. Usage above those allowances can be billed; monitor the Cloudflare billing dashboard and configure usage alerts. See the official [R2 pricing](https://developers.cloudflare.com/r2/pricing/) and [R2 setup guide](https://developers.cloudflare.com/r2/get-started/).

Database rows store opaque object names only. Keep the bucket private, restrict the API token to this bucket, configure lifecycle/retention rules only after product policy is decided, and arrange backups/export for critical user media. This code supports persistent storage but does not create the user's Cloudflare account, bucket, or credentials.

## Casting projects

- `POST /api/v1/casting-projects` — hirer creates a project.
- `GET /api/v1/casting-projects/mine` — hirer lists only their own projects.
- `GET /api/v1/casting-projects/open` — authenticated artists browse open projects; optional `q`, `category`, `city`, `offset`, and `limit` filters.
- `PUT /api/v1/casting-projects/{project_id}` — owning hirer edits a project.
- `PATCH /api/v1/casting-projects/{project_id}/close` — owning hirer closes a project.
- `POST /api/v1/casting-projects/{project_id}/applications` — artist applies with a short introduction; one application per artist per project.
- `GET /api/v1/casting-projects/my-applications` — artist lists their own applications.
- `GET /api/v1/casting-projects/{project_id}/applications` — owning hirer views applicants and their application messages.
- `PATCH /api/v1/casting-projects/{project_id}/applications/{application_id}` — owning hirer sets an application to `shortlisted`, `rejected`, or `selected`.
- `GET /api/v1/casting-projects/my-applications` — artist sees each application with project details and its current status.

Casting project responses intentionally omit hirer email and phone. Only active hirers' open projects appear in artist browsing. Project-scoped communication is available only to the artist who applied and the hirer who owns that casting project. It does not provide global direct messages. Message endpoints: `GET /api/v1/casting-applications/{application_id}/messages` and `POST /api/v1/casting-applications/{application_id}/messages` (JSON body: `{\"body\": \"...\"}`). The first-layer text filter blocks common phone-number, email, URL, and social/contact-handle patterns. This filter is not foolproof; image/video OCR, QR-code detection, stronger moderation, reporting, rate limits, and admin enforcement are still required before production.

Image uploads accept verified JPEG, PNG, and WEBP images only, with an 8 MB limit. Video uploads accept MP4, MOV, and WebM containers, validate the container signature instead of trusting only the filename, and enforce a 100 MB server-side limit. The mobile picker limits selected clips to five minutes. Videos and images use random storage names and are written to a private S3-compatible bucket in production (or private local storage for development). Returned media URLs are API endpoints, not public bucket links; every read requires the existing Bearer-token authorization checks. Video retrieval supports HTTP byte ranges so native Android/iOS players can stream and seek without downloading the entire object. Public hirers can play videos only while the artist has attached them to a public portfolio item; private items remain owner-only.

Configure bucket quotas/usage alerts, backup/export and retention/deletion policy before public launch. Never put private uploads in Git, mobile assets, or a public bucket.

## Important before production

This is an initial development implementation, not a production-ready system. Email verification and login throttling now have additive migrations; phone verification, monitoring, secure admin provisioning, and the remaining security tests are still required before public launch. Alembic configuration is present under `alembic.ini` and `migrations/`, but a full baseline revision is deliberately deferred: inspect and back up each target database before creating or applying one. `create_all` remains a local-development convenience and does not migrate existing production tables. Do not commit secrets or real user data.

### In-app notifications

Authenticated users can list their own notifications at `GET /api/v1/notifications`, read the unread count at `GET /api/v1/notifications/unread-count`, mark one item read at `POST /api/v1/notifications/{id}/read`, or mark all read at `POST /api/v1/notifications/read-all`. Notifications are generated for new casting applications, application status changes, auditions, and casting messages. Every query is scoped to the authenticated user.

This is an in-app notification inbox. Durable push-outbox and FCM worker code are implemented below, but live FCM delivery remains inactive until provider credentials, device-token registration, platform Firebase configuration, and a separately deployed worker are configured.

### Database migrations

From the `backend` directory, install `requirements.txt`, then inspect the migration setup with `alembic heads` and `alembic history`. Before creating a baseline for an existing database, verify its actual schema and take a restorable backup. Review every autogenerated revision manually. Apply only reviewed revisions with `alembic upgrade head`; never stamp an existing database without confirming that its schema matches the migration history.

## Admin control panel APIs

Admin access is fail-closed and is configured only by the server operator using the comma-separated `ADMIN_USER_IDS` environment variable. Add the numeric ID of an already-created trusted account; there is no public admin registration or role-promotion endpoint. Keep this variable private and configure it only in the backend hosting environment.

- `GET /api/v1/admin/me` — confirms whether the authenticated account is allowlisted.
- `GET /api/v1/admin/overview` — summary counts for users, pending message reports, and pending photo verifications.
- `GET /api/v1/admin/message-reports?status=pending` — list reports (statuses: pending, reviewed, dismissed, all).
- `PATCH /api/v1/admin/message-reports/{report_id}` — review a pending report with JSON `{"decision":"reviewed"}` or `{"decision":"dismissed"}`.
- `GET /api/v1/photo-verification/admin/pending` and `PATCH /api/v1/photo-verification/admin/{verification_id}` — review photo verification requests.

Report review records a moderation decision; it does not automatically suspend a user or delete a message. Those consequential actions require a separate audited moderation workflow. Configure `ADMIN_USER_IDS` before using these endpoints; if unset, admin access is denied.


## Admin account moderation

- `GET /api/v1/admin/users?role=all&search=&limit=50&offset=0` — list artist and hirer accounts without exposing email or phone.
- `PATCH /api/v1/admin/users/{user_id}/status` — set `is_active` and provide a required reason (minimum 3 characters); every status change is recorded.
- `GET /api/v1/admin/account-actions` — view the account suspension/reactivation audit log.
- Only allowlisted admins can use these endpoints. Admin accounts cannot be changed through this workflow.

### Durable push delivery and worker

Every in-app notification is written to a durable push outbox in the same database transaction. The separate worker claims due rows with a lease, sends FCM HTTP v1 messages, records per-device successes, and retries transient failures with bounded exponential backoff. Invalid FCM device tokens are deactivated. Multiple worker instances can safely share the outbox.

Run a dedicated worker service with the backend code and the same database configuration:

```bash
python -m app.push_worker
```

Set `PUSH_WORKER_POLL_SECONDS` (default `5`) and `PUSH_WORKER_BATCH_SIZE` (default `25`, maximum `100`) as needed. Configure `FCM_PROJECT_ID` and `FCM_SERVICE_ACCOUNT_JSON` as encrypted service environment variables. The JSON value must be the service-account JSON for the same project ID. Never commit the JSON, private key, device tokens, or OAuth access tokens. If FCM credentials are absent, the worker marks delivery disabled while the in-app inbox remains available.

The mobile app also requires platform Firebase configuration supplied securely by the app operator (Android Firebase app configuration and iOS GoogleService-Info.plist/APNs setup). Those platform files and production credentials are deliberately not committed. FCM delivery is not active until the worker and provider configuration are deployed.


## Trust, verification, and casting reviews

- Hirers can submit organization verification at `POST /api/v1/hirer-verification` and view their own status at `GET /api/v1/hirer-verification/me`.
- Authenticated members can view the public verification badge at `GET /api/v1/hirer-verification/{hirer_user_id}/public`; only approved organizations are shown as verified.
- Allowlisted admins review requests through `GET /api/v1/admin/hirer-verifications` and `PATCH /api/v1/admin/hirer-verifications/{verification_id}`.
- Artists can privately report a casting project through `POST /api/v1/casting-projects/{project_id}/reports`. Admin review is available through `GET /api/v1/admin/casting-project-reports` and `PATCH /api/v1/admin/casting-project-reports/{report_id}`.
- Casting completion requires confirmation from both participants. Reviews are restricted to the participants of a completed casting, with duplicate-review and review-report controls.

These workflows record submissions and moderation decisions; they do not replace human due diligence, legal verification, or a complete fraud-prevention operation.

## Artist social profile

Authenticated users can read an artist's follower/fan summary at `GET /api/v1/profile/artists/{artist_user_id}/social`, follow at `POST /api/v1/profile/artists/{artist_user_id}/follow`, and unfollow at `DELETE /api/v1/profile/artists/{artist_user_id}/follow`. Public visibility and active-account checks apply. A fan count is the active artist-role subset of followers.

## Wallet ledger (read-only API)

- `GET /api/v1/wallet` — creates or retrieves the authenticated user's INR wallet and returns its balance in paise.
- `GET /api/v1/wallet/transactions?limit=25&offset=0` — returns that user's paginated transaction history.

The balance includes posted ledger entries only. Ledger transaction rows are protected by append-only database guards and constrained status transitions. There is no client-facing credit/debit endpoint, Add Money, withdrawal, payment-provider integration, or live money movement. Do not manually insert posted transactions or treat this foundation as a production payment system.

 
## Optional AI casting-match assistance

The app's deterministic, explainable local matching remains the default and works without an external AI service. An OpenAI-compatible provider can optionally rerank casting recommendations only when the operator configures `AI_API_KEY` and `AI_MODEL` and the signed-in user explicitly opts in for an individual request using `use_external_ai=true` on either `GET /api/v1/ai/recommendations` or `GET /api/v1/ai/projects/{project_id}/matches`.

The optional provider receives only job-relevant category, city, casting title, and public portfolio sample-count fields. It does not receive names, account IDs, email addresses, phone numbers, photos, biographies, free-form casting briefs, application messages, or other contact details. Provider calls require HTTPS for remote hosts, disable redirects, use short timeouts, validate candidate references and scores, and fall back to local scores on any provider error. Do not put provider credentials in the mobile app or Git; configure them only in the backend secret manager. Suggestions are advisory and never select, reject, or hire an artist.
