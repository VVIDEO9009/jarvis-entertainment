# Secrets and local configuration policy

## Never commit secrets

- Keep API keys, passwords, JWT signing keys, access tokens, database credentials,
  private certificates, and provider service-account files in an approved secret
  manager or local environment file.
- Never paste real credentials or real user records into prompts, issue reports,
  source comments, test fixtures, screenshots, or logs.
- Use synthetic identities and dummy values in tests and examples.
- Do not print environment variables or credential-bearing request headers in logs.

## Local backend setup

1. Copy `backend/.env.example` to a local `.env` file if you use an environment
   loader, or export the listed variables in your shell.
2. Replace the JWT placeholder with a unique, high-entropy secret generated locally.
3. Set `ADMIN_USER_IDS` only to the numeric IDs of explicitly authorized admin
   accounts in the local/test environment.
4. Set `DATABASE_URL` only when a database other than local SQLite is required.
5. Configure production values in the hosting platform's secret/environment settings,
   never in Git. Do not use development credentials in production.

The application reads configuration from process environment variables. A local
`.env` file is a private convenience; it must not be committed.

## If a secret is exposed

Treat it as compromised: revoke or rotate it at the provider, update the relevant
secret store, review access/audit logs, and remove it from active code and history
using the repository's incident process. Deleting a visible value from the latest
commit alone does not invalidate the credential or remove it from Git history.

## AI and user data

External AI provider credentials must remain outside the repository. Only send
minimum necessary data after explicit user consent. Do not log prompts or personal
data unnecessarily. AI outputs are advisory and must not make automated hiring,
casting, or other high-impact decisions.
