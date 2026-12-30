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
- `GET /api/v1/casting-projects/open` — authenticated artists browse open projects; optional `q`, `category`, `city`, `offset`, and `limit` filters.
- `PUT /api/v1/casting-projects/{project_id}` — owning hirer edits a project.
- `PATCH /api/v1/casting-projects/{project_id}/close` — owning hirer closes a project.
- `POST /api/v1/casting-projects/{project_id}/applications` — artist applies with a short introduction; one application per artist per project.
- `GET /api/v1/casting-projects/my-applications` — artist lists their own applications.
- `GET /api/v1/casting-projects/{project_id}/applications` — owning hirer views applicants and their application messages.
- `PATCH /api/v1/casting-projects/{project_id}/applications/{application_id}` — owning hirer sets an application to `shortlisted`, `rejected`, or `selected`.
- `PATCH /api/v1/casting-projects/{project_id}/applications/{application_id}/audition/response` — the invited artist accepts or declines a scheduled audition; the hirer receives an in-app and push notification. Repeating the same response is idempotent, and changing a recorded response is rejected.
- `GET /api/v1/casting-projects/my-applications` — artist sees each application with project details and its current status.

Casting project responses intentionally omit hirer email and phone. Only active hirers' open projects appear in artist browsing. Project-scoped communication is available only to the artist who applied and the hirer who owns that casting project. It does not provide global direct messages. Message endpoints: `GET /api/v1/casting-applications/{application_id}/messages` and `POST /api/v1/casting-applications/{application_id}/messages` (JSON body: `{\"body\": \"...\"}`). The first-layer text filter blocks common phone-number, email, URL, and social/contact-handle patterns. This filter is not foolproof; image/video OCR, QR-code detection, stronger moderation, reporting, rate limits, and admin enforcement are still required before production.

Uploads currently accept verified JPEG, PNG, and WEBP images only, with an 8 MB limit. The server detects the actual image format instead of trusting the filename or client MIME type. Files use random storage names and are stored in a private local directory outside static/public serving. The returned media URL requires the artist's Bearer token; it is not a public share link.

This is a development-only local storage implementation. Before production, move storage behind a private object-storage adapter, add authenticated access or short-lived signed URLs, upload rate limits, quotas, malware/content scanning as appropriate, retention/deletion policies, database migrations, and security tests. Back up uploaded files securely. Do not put private uploads in Git or serve the folder as static content.

## Important before production

This is an initial development implementation, not a production-ready system. Email verification and login throttling now have additive migrations; phone verification, monitoring, secure admin provisioning, and the remaining security tests are still required before public launch. Alembic configuration is present under `alembic.ini` and `migrations/`, but a full baseline revision is deliberately deferred: inspect and back up each target database before creating or applying one. `create_all` remains a local-development convenience and does not migrate existing production tables. Do not commit secrets or real user data.

### In-app notifications

Authenticated users can list their own notifications at `GET /api/v1/notifications`, read the unread count at `GET /api/v1/notifications/unread-count`, mark one item read at `POST /api/v1/notifications/{id}/read`, or mark all read at `POST /api/v1/notifications/read-all`. Notifications are generated for new casting applications, application status changes, auditions, and casting messages. Every query is scoped to the authenticated user.

This is an in-app notification inbox. Durable FCM push delivery is implemented through the outbox worker described below, but it is not active in production until the reviewed database migration, FCM credentials, device-token registration, and a separate worker service are configured. APNs-specific delivery still requires platform-specific provider configuration.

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


## Optional AI provider for profile coaching

The deterministic matching and local profile coach work without external AI credentials. To enable enhanced profile-coaching suggestions, configure an OpenAI-compatible Chat Completions endpoint in the backend environment:

```bash
export AI_API_BASE_URL="https://api.openai.com/v1"
export AI_API_KEY="your-provider-issued-key"
export AI_MODEL="your-enabled-model"
```

The provider integration is opt-in: without all required settings, the API uses the local deterministic coach. Only role, artist category, city, public portfolio sample count, and whether an organization name is present are sent. Names, email addresses, phone numbers, photos, biographies, and messages are not sent. Remote endpoints must use HTTPS; HTTP is permitted only for localhost development. Requests have a short timeout, redirects are disabled, provider errors are not exposed to clients, and local coaching remains the fallback. Provider suggestions are guidance only and never make casting or hiring decisions.

Keep the API key in the hosting provider's secret/environment manager. Never commit it to Git or put it in the Flutter app.


### Reliable push delivery (durable outbox)

Every new in-app notification now creates a push-outbox row in the same database transaction. A separate worker claims due rows using a lease, sends to active FCM devices, records successful device IDs, deactivates unregistered tokens, marks notifications with no active devices as `no_devices`, and retries transient failures with exponential backoff (30 seconds up to 6 hours, maximum 8 attempts). Expired worker leases are reclaimable after a process crash. Delivery is at-least-once: a crash during an in-flight FCM request can cause that one device to receive a duplicate; clients should deduplicate using the stable `notification_id` in the FCM data payload.

Apply the additive migration after reviewing the target database and taking a restorable backup:

```bash
cd backend
alembic upgrade head
```

Run the worker as a separate backend worker process using the same database and FCM environment secrets as the API:

```bash
cd backend
python -m app.push_worker
```

Optional worker settings: `PUSH_WORKER_POLL_SECONDS` (default 5) and `PUSH_WORKER_BATCH_SIZE` (default 25; maximum 100). Configure `FCM_PROJECT_ID` and `FCM_SERVICE_ACCOUNT_JSON` through the hosting provider's secret manager. Without valid matching credentials, outbox entries are marked `disabled` while in-app notifications remain available. Do not put credentials in Git.

The API background task is only a low-latency delivery hint; the durable outbox worker is the recovery mechanism. Production delivery is not active until the migration is reviewed/applied and a separate worker service is configured by an operator.
