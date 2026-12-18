# Google Sign-In API Contract

**Status:** Design contract for the next backend implementation step. This document does not claim that the endpoint or application sessions are implemented.

## Goal

Turn the existing Google ID-token verifier into a safe backend sign-in flow without trusting client-supplied identity claims. Google verifies the user's identity; Paddy App owns its user identity, workspace access, and application session.

## Endpoint

### `POST /v1/auth/google`

Request:

```json
{
  "id_token": "<Google-issued ID token>"
}
```

Rules:

- Accept only a non-empty string within a documented maximum request size.
- Verify the token on the backend with the configured Google client ID.
- Reject invalid signature, issuer, audience, expiry, missing subject, or unverified email.
- Never accept `user_id`, `google_subject`, `email_verified`, or workspace roles as authoritative request fields.
- Never log or persist the raw Google ID token.

Successful response (target contract):

```json
{
  "user": {
    "id": "<Paddy App UUID>",
    "email": "verified@example.com",
    "display_name": null
  },
  "session": {
    "access_token": "<Paddy App-issued token>",
    "token_type": "Bearer",
    "expires_in": 900
  }
}
```

The session token must be issued by Paddy App, not be the Google ID token. Refresh/session rotation and revocation must be specified and implemented before production release. Do not return a placeholder token.

## Identity resolution

1. Resolve an existing account by the unique pair `(provider='google', provider_subject=<verified sub>)`.
2. If found, update only mutable profile snapshots such as verified email and last-login timestamp, then issue a Paddy App session.
3. If not found, create a user and Google identity atomically, then issue a session.
4. Do not merge accounts by matching email alone. Account linking requires a separate authenticated and verified flow.
5. Concurrent first sign-ins for the same Google subject must resolve to one identity using database uniqueness and transaction-safe conflict handling.

## Workspace onboarding

Google sign-in must not silently grant access to an existing business. After identity resolution:

- Return only workspaces for which the user has an active membership.
- If the user has no workspace, return an explicit onboarding state so the client can create a farmer or trader workspace through a separately authorized endpoint.
- Invitations must be accepted by the invited, authenticated identity; never infer membership from email similarity alone.
- Workspace role and status are always read from the database.

## Failure responses

| HTTP | Meaning |
|---|---|
| 400 | Missing, malformed, or oversized request |
| 401 | Invalid or untrusted Google ID token |
| 409 | Explicit identity conflict requiring a recovery/linking flow |
| 503 | Required identity/session service unavailable |

Responses must not reveal token-verification internals, database details, secrets, or whether an unrelated account exists for a particular email.

## Security and acceptance tests

- Valid token creates exactly one Paddy App user and Google identity.
- Repeated sign-in with the same Google subject returns the same user.
- Concurrent first sign-ins cannot create duplicate users or identities.
- Matching email with a different Google subject never silently merges accounts.
- Wrong audience, invalid signature, expired token, invalid issuer, and unverified email are rejected.
- Missing Google client configuration fails closed and does not create a user.
- Client-supplied identity or role fields cannot override verified claims or database membership.
- Raw Google ID tokens never appear in application logs or persistent storage.
- A signed-in user receives no workspace data without an active membership.
- Session issuance, expiry, refresh, and revocation are tested before the endpoint is called production-ready.

## Implementation order

1. Define and test the session-token mechanism and its key/configuration lifecycle.
2. Add transaction-safe Google identity resolution using the existing schema.
3. Add `POST /v1/auth/google` with strict request validation and sanitized errors.
4. Add workspace-list/onboarding response using database-derived active memberships.
5. Add cross-user and cross-workspace isolation tests, including PostgreSQL integration tests.
6. Update the mobile client only after the backend contract and tests are stable.
