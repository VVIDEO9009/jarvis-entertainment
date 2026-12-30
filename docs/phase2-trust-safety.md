# Phase 2 — Hirer Verification & Trust Safety

## Goal
Increase marketplace trust without collecting unnecessary sensitive identity data or automating high-impact account and hiring decisions.

## Workstream batch
1. **Hirer organization verification**
   - Hirers can submit organization name/type, public website, and a short public business reference.
   - Validate website URLs (HTTPS only); never request or store Aadhaar, PAN, passwords, payment details, or private identity-document images.
   - Verification is pending until an allowlisted Admin manually approves or rejects it.
   - Only an Admin-approved organization receives a clearly labelled verified-hirer badge.

2. **Casting project reporting**
   - Artists can report a suspicious casting listing with a constrained reason and optional details.
   - Enforce one report per user per project and prevent reporting one's own project.
   - Keep project reports private to the reporter and authorized Admins.

3. **Admin review and advisory risk signals**
   - Admins can list and review pending verification requests and project reports.
   - Record reviewer, decision, timestamp, and a bounded review note.
   - Risk signals are advisory only; repeated reports require distinct reporters and distinct messages/projects as appropriate.
   - Never auto-reject a listing, suspend an account, or make a casting/hiring decision from a risk score.

4. **Flutter user and Admin workflows**
   - Hirer verification submission/status screen.
   - Artist report action and concise anti-scam reminder.
   - Admin review panels with isolated loading/error states so optional trust-safety failures do not block the core Admin dashboard.
   - Keep the existing Frosted Glass design language and compact, readable typography.

## Acceptance criteria
- Role and ownership checks cover every write/read endpoint.
- Duplicate reports and duplicate verification submissions are handled safely and idempotently.
- Public casting responses expose only approved verification status; no private verification references or report details.
- Admin-only decisions are auditable.
- Migration is additive and has a tested downgrade; no production migration is run as part of development.
- Backend tests cover authorization, validation, duplicate handling, manual approval/rejection, badge visibility, report privacy, and advisory-only risk signals.
- Flutter analysis and Android debug/release CI builds pass.
- No secrets or real user data are committed.
- No physical-device installation/testing until the planned development is complete and explicitly authorized.

## Delivery boundaries
- Development and CI only in this phase.
- No production deployment, database migration, paid infrastructure, or production configuration changes without separate explicit approval.
- The previously paused AI Brain work (PRs #34–38) remains paused and is not part of this phase.
