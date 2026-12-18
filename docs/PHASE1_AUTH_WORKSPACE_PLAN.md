# Phase 1 implementation slice: sign-in and workspace foundation

## Goal

Turn the existing Google ID-token verifier into a real, secure application sign-in flow before exposing trader or farmer records. A verified Google identity is not yet an application session and must never be treated as workspace authorization.

## Current baseline

- `src/paddy_app/auth.py` verifies Google ID-token signature, issuer, expiry, audience, and verified email.
- PostgreSQL migrations define users, Google auth identities, workspaces, memberships, and tenant row-level security.
- `src/paddy_app/api.py` currently exposes only process liveness and database readiness.
- There is no application session endpoint, session persistence/revocation, workspace selection API, or authenticated request context.

## Implementation status (2026-12-18)

The first backend slice is implemented on this branch:

- `POST /auth/google`: validates a Google ID token and returns a 30-day opaque Paddy App bearer session.
- `GET /auth/me`: validates the application session.
- `POST /auth/logout`: revokes the current session.
- `POST /workspaces`: creates a trader, farmer, or mixed workspace and owner membership atomically.
- `GET /workspaces`: lists active memberships for the signed-in user.
- `GET /workspaces/{workspace_id}`: returns details only after active membership authorization.
- Migration `0006_app_sessions.sql`: stores SHA-256 token digests, expiry, revocation, and limited user-agent metadata; session writes are RLS-scoped.
- API tests and PostgreSQL migration/RLS integration coverage have been added.

A successful CI run has completed on an earlier commit in this PR. Later security refinements are being rechecked by CI; do not treat this slice as release-ready until the latest head is green.

## Work sequence

### A. Persistent application sessions

- Add a migration for opaque, high-entropy session tokens stored only as cryptographic hashes.
- Store user ID, creation/expiry timestamps, revocation timestamp, and safe device metadata.
- Add indexes and constraints for active-session lookup and expiry.
- Never persist Google ID tokens or raw application session tokens.
- Define a bounded session lifetime and explicit revocation behavior.

### B. Google sign-in exchange

- Accept only a Google ID token over HTTPS.
- Verify it server-side with the existing verifier.
- Resolve identity by the immutable Google `sub` claim, not by email.
- Create a local user and Google identity atomically on first sign-in; do not merge accounts by matching email.
- Reject disabled users and handle concurrent first sign-ins safely.
- Issue an opaque application session only after the database transaction succeeds.
- Do not return Google access or refresh tokens.

### C. Authenticated user and workspace APIs

- Add a dependency that validates the application session and resolves the local user.
- List only active workspace memberships for the authenticated user.
- Select a workspace only after checking active membership on the server.
- Set transaction-local `app.current_user_id` and `app.current_workspace_id` for database work; never trust client-supplied user or workspace IDs as authorization.
- Add logout/revocation and ensure revoked/expired sessions fail closed.

### D. Verification and release gate

- Unit tests: invalid, expired, wrong-audience, unverified-email, and tampered Google tokens.
- Database integration tests: first login, repeat login, concurrent identity creation, disabled user, workspace isolation, revoked session, and expired session.
- API tests: no session, invalid session, revoked session, workspace enumeration denial, and successful authorized selection.
- Run the complete Python test suite and Ruff in CI.
- Do not mark sign-in complete until the PostgreSQL integration tests pass.

## Not included in this slice

- Purchase/sale posting, party ledger, payments, stock, farmer diary, voice assistant, or mobile production release. Those depend on a working authenticated workspace context.
- No debug APK is required for this backend slice.

## Acceptance criteria

A user can sign in with a verified Google account, receive a revocable Paddy App session, and see/select only workspaces where they have active membership. No client-supplied email, user ID, or workspace ID can grant access. All behavior is covered by automated tests.
