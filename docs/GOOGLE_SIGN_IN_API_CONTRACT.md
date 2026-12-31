# Google Sign-In API Contract

**Status:** Initial implementation exists on `feat/google-authenticated-sessions`. This is not a production-ready authentication release.

## Goal

Google verifies identity. Paddy App creates its own local identity, issues an opaque application session, and derives workspace access only from active database membership.

## Implemented endpoints

### `POST /auth/google`

Request:

```json
{
  "credential": "<Google-issued ID token>"
}
```

The backend verifies the Google ID token against the configured client ID, including issuer, audience, expiry, subject, and verified email. The client cannot supply authoritative user IDs, Google subjects, verification flags, or roles.

Successful response:

```json
{
  "access_token": "<Paddy App opaque bearer token>",
  "token_type": "bearer",
  "expires_at": "<UTC ISO-8601 timestamp>",
  "user": {
    "id": "<Paddy App UUID>",
    "email": "verified@example.com",
    "is_new": false,
    "needs_workspace_setup": false
  },
  "workspaces": [
    {
      "id": "<workspace UUID>",
      "name": "Example",
      "workspace_type": "farmer",
      "role": "owner"
    }
  ]
}
```

The current implementation generates a 256-bit random opaque token and stores only its SHA-256 digest. The response is marked `Cache-Control: no-store` and `Pragma: no-cache`. The current configured lifetime is **30 days**.

### `GET /auth/me`

Requires `Authorization: Bearer <Paddy App token>`. Returns the authenticated local user and only active workspace memberships.

### `POST /auth/workspace`

Requires an active Paddy App session. Creates the first workspace for that user with type `farmer`, `trader`, or `mixed`. Database locking prevents duplicate first-workspace setup.

### `POST /auth/logout`

Requires the current bearer session and revokes that session. Other device sessions are not revoked.

## Identity and workspace rules

1. Identity resolution uses the verified, immutable Google subject, never email matching alone.
2. First sign-in creates the local user and Google identity in one database transaction.
3. Repeat sign-in reuses the same local user and updates verified email/last-login metadata.
4. Workspace data is returned only for active memberships read from the database.
5. Workspace creation is limited to an authenticated user who has not completed initial workspace setup.
6. Database access must use a restricted runtime role, not a table owner, superuser, or BYPASSRLS role. The backend connection helper now checks the connected role and rejects superuser, BYPASSRLS, and roles that own or inherit membership in roles owning RLS-protected tables. Deployment grants and live production-role verification remain required.

## Current limitations — release blockers

- No refresh-token/session-rotation endpoint. Sessions currently last 30 days and can be revoked only by logout or database-side administrative action.
- No distributed login rate limiting or abuse throttling is implemented yet.
- Production database role provisioning and explicit least-privilege function/table grants are not yet implemented or deployment-verified. Runtime connection checks now reject superuser, BYPASSRLS, and RLS-table-owner roles; this does not replace correct deployment grants or live verification. The application role must never use the Supabase admin/postgres credential.
- Cross-user/workspace isolation needs continued adversarial and end-to-end coverage against the actual deployed role.
- Android Google Sign-In client configuration (including the correct web client ID and signing fingerprints) must be verified in a real release build.
- Mobile sign-in and workspace setup are wired to these endpoints, but the complete farmer/trader workflows and offline synchronization are not complete.

## Failure behavior

| HTTP | Meaning |
|---|---|
| 401 | Invalid Google identity, missing/invalid bearer token, or inactive/expired session |
| 409 | Initial workspace setup already completed |
| 422 | Invalid request or workspace details |
| 503 | Google sign-in configuration or authentication/database service unavailable |

Responses must not expose token-verification internals, database errors, credentials, or secrets.

## Required acceptance tests before production

- Valid, invalid, expired, wrong-audience, wrong-issuer, and unverified-email Google tokens.
- Repeated and concurrent first sign-ins for the same Google subject.
- Same email with a different Google subject never silently merges accounts.
- Inactive user, expired session, revoked session, and logout behavior.
- Cross-user and cross-workspace membership isolation.
- Duplicate/parallel first-workspace creation.
- Runtime database role rejected if it is superuser, BYPASSRLS, or owner/member of RLS-protected tables.
- Raw Google ID and Paddy App bearer tokens never appear in logs or persistent storage.
- Mobile secure-storage restore and logout behavior.
- Login rate limiting and session lifetime/rotation policy.
- Android Google Sign-In configuration in a release build.

No APK build or release is part of this authentication milestone.
