# Push delivery and persistent media configuration

## Durable push worker

Notifications are inserted into the in-app inbox and a matching
`push_notification_outbox` row is created in the same database transaction.
The API does not depend on a request staying open for delivery.

Run a separate long-lived worker from the backend directory:

```bash
python -m app.push_worker
```

The worker uses the same database as the API and polls pending outbox rows.
It supports multiple worker processes through database row locking and leases.
Retry delay starts at 30 seconds, doubles on each failure, and is capped at
six hours; after eight attempts the item is marked failed. Set
`PUSH_WORKER_POLL_SECONDS` (default 5) and
`PUSH_WORKER_BATCH_SIZE` (default 25, maximum 100) to tune polling.

For Render, create a **Background Worker** in the same project and connect it
to this repository and the same branch as the API. Set its root directory to
`backend`, build command to `pip install -r requirements.txt`, and start
command to `python -m app.push_worker`. Copy the API's database connection
environment variable into the worker. Do not create a second database.

## Firebase Cloud Messaging

The worker sends messages through FCM HTTP v1. Configure these environment
variables in the API/worker environment (never commit credential values):

- `FCM_PROJECT_ID`: Firebase project ID.
- `FCM_SERVICE_ACCOUNT_JSON`: complete service-account JSON, stored as a
  platform secret. Its `project_id` must exactly match `FCM_PROJECT_ID`.

On Android, add the Firebase project's `google-services.json` to
`mobile/android/app/` through a secure deployment/configuration process and
complete the native Firebase setup for the Flutter app. On iOS, add the
Firebase plist and APNs credentials/capabilities through the normal protected
iOS release workflow. The repository intentionally contains no Firebase
service-account or app configuration secrets. If Firebase native config is
absent, the client safely leaves login and the in-app notification inbox
available, but device registration/push delivery will not be active.

## Persistent private media storage

Set `UPLOAD_STORAGE_DIR` on the API service to the mount path of its persistent
disk (for example, `/var/data/jarvis-private-media`). Attach a persistent disk
at that exact path in the hosting platform. Both the normal private upload
directory and its `quarantine` subdirectory are stored below this path.
Keep the disk private; uploaded files are served only through the authenticated
portfolio endpoint. A database backup alone does not back up the media files.

## Database migration

Before enabling the worker, apply the new Alembic migration from the backend
directory:

```bash
alembic upgrade head
```

The migration adds device-token registration and the durable push outbox.
Do not run production migrations from CI. Back up the production database and
confirm the target database before applying it.
