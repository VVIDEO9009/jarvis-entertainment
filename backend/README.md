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

## Initial authentication endpoints

- `POST /api/v1/auth/register/artist`
- `POST /api/v1/auth/register/hirer`
- `POST /api/v1/auth/login`

Passwords are stored as Argon2 hashes, never as plaintext. Login returns a short-lived JWT access token. Keep `JWT_SECRET` private and use HTTPS in deployed environments.

## Important before production

This is an initial development implementation, not a production-ready authentication system. Add Alembic migrations, email/phone verification, password reset, login throttling, stricter CORS origins, refresh-token/session revocation, monitoring, and security tests before public launch. Do not commit secrets or real user data.
