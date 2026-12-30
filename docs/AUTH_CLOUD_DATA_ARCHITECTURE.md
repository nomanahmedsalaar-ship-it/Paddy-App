# Authentication, Cloud Data & Sync Architecture

## Status and scope

This document defines the architecture for Google sign-in, user-owned cloud records, business/farm sharing, backup, and offline synchronization. The Google verification, revocable session, initial workspace-creation database functions, and HTTP endpoints are now implemented on the authentication feature branch. Cross-device backup, refresh-token rotation, complete workspace authorization, and offline sync remain incomplete.

## 1. Core decision: Google verifies identity; Paddy App stores the data

- Users sign in with **Continue with Google** using Google OAuth / OpenID Connect.
- Paddy App validates the Google ID token on the backend. The backend identifies the account using Google's stable subject identifier (sub), not the email address alone.
- Paddy App stores business and farm records in its own application database.
- Google passwords are never requested, collected, or stored by Paddy App.
- Google access/refresh tokens are not needed for basic sign-in. If a future Google integration needs them, request minimum scopes, encrypt tokens, and explain the purpose.
- A Google account is an identity/login method; it is not the database, and Gmail is not where ledger records are stored.

## 2. Account and workspace model

Keep personal identity separate from the business or farm whose records are being managed.

Main entities:
- **User**: one Paddy App identity, linked to a verified Google subject and normalized email.
- **Workspace**: a farmer's personal farm workspace or a trader/business workspace.
- **WorkspaceMember**: links users to workspaces with an explicit role and permissions.
- **Party / Farmer / Supplier / Buyer**: business contacts stored within a workspace.
- **Business records**: purchases, sales, payments, advances, expenses, inventory movements, quality details, farm fields, crop seasons, activities, irrigation, harvest, and reports.
- **AuditEvent**: records who created or changed a record, when, and what changed.
- **SyncOperation**: tracks offline changes until the server accepts them.

A user may belong to more than one workspace. A workspace may have more than one authorized member. Records belong to a workspace, with the creating user recorded for accountability.

## 3. Data ownership and isolation

- Every workspace-owned record must carry a non-null workspace_id.
- Every API request must be authenticated and authorized against the requested workspace and action.
- Enforce workspace isolation in backend authorization and, where supported, database row-level security. UI hiding alone is not security.
- A member can access only workspaces they belong to and actions their role permits.
- Workspace owner/admin can invite or remove members and grant/revoke roles. Sensitive actions must be audited.
- Never expose one customer's records to another customer, even if they guess an ID or change a URL.
- Apply server-side authorization to exports, backups, search, reports, and sync endpoints too.

### Initial roles

- **Owner**: full control, workspace settings, members, exports, and deletion requests.
- **Manager**: operational records and reports; cannot transfer ownership or remove the owner.
- **Munshi / Staff**: create and view only records allowed by the owner.
- **Viewer**: read-only access to explicitly shared workspace data.

Permissions should be action-based and configurable. Do not give every signed-in user access to every workspace.

## 4. Suggested logical database model

Use a relational database (PostgreSQL is the recommended production target) with migrations and foreign keys. Finalize the exact schema alongside the backend framework and tested migration strategy.

| Table | Important fields / purpose |
|---|---|
| users | id, google_subject (unique), email, display_name, created_at, status |
| workspaces | id, name, workspace_type (farm/trading/mixed), owner_user_id, created_at |
| workspace_members | workspace_id, user_id, role, status, invited_by, joined_at |
| parties | id, workspace_id, party_type, name, contact_details, opening_balance |
| transactions | id, workspace_id, party_id, type, date, status, created_by, totals |
| transaction_lines | id, transaction_id, item/variety, quantity, unit, rate, amount |
| payments | id, workspace_id, party_id, transaction_id, amount, method, date |
| inventory_lots | id, workspace_id, variety, quality, location, quantity, unit |
| inventory_movements | id, workspace_id, lot_id, movement_type, quantity, source_record_id |
| farms_fields | id, workspace_id, farmer_party_id, field_name, area, area_unit |
| crop_seasons | id, workspace_id, field_id, crop, variety, season, dates, status |
| farm_activities | id, workspace_id, season_id, activity_type, date, quantity, unit, cost |
| audit_events | id, workspace_id, actor_user_id, record_type, record_id, action, timestamp |
| sync_operations | id, workspace_id, user_id, device_id, client_operation_id, status, server_version |

This is a logical starting model, not a final SQL migration. Financial amounts must use exact decimal/numeric types, not floating-point. Quantities retain their unit. Local unit conversions must be explicitly configured and versioned; never hard-code one universal maund/bag conversion.

## 5. Sign-in and first-use flow

1. User taps **Continue with Google**.
2. Google performs the sign-in/consent flow.
3. Paddy App backend validates the ID token (signature, issuer, audience, expiry) and reads the stable Google subject and verified email.
4. Backend finds or creates the Paddy App user using the stable Google subject.
5. New user creates a personal farm or trading workspace, or accepts an invitation to an existing workspace.
6. User sees only workspaces they are authorized to access.
7. On later devices, the same Google account signs in and retrieves authorized workspace data from the server.

If a user's email address changes, the stable Google subject preserves identity. Do not merge accounts solely because email strings look similar. Account linking and recovery need an explicit, verified process.

## 6. Cloud storage, backup, and recovery

- Store operational data in Paddy App's managed database, not in Gmail.
- Backups are server-side, encrypted at rest and in transit, access-controlled, and monitored.
- Define backup frequency, retention, restore-point objectives, and recovery procedures before production launch.
- Test restoration into a separate environment; a successful backup job alone is not proof that recovery works.
- Users should be able to export workspace records in understandable formats (CSV/PDF where appropriate).
- Workspace export and deletion must verify owner-level permission and be audited.
- Do not promise backup or restore until the full process is implemented and tested.

## 7. Offline-first capture and synchronization

- Cache only the minimum workspace data needed on a device; protect local storage and clear it on sign-out where appropriate.
- Offline entries are visibly marked **Pending sync** until the server confirms them.
- Each client operation has a unique idempotency key so retries do not create duplicate payments or transactions.
- Financial records are append-oriented: corrections create an auditable adjustment/reversal rather than silently overwriting history.
- Server validates permissions, units, references, and deterministic calculations before accepting a sync operation.
- Conflicts must be visible to the user. Never silently choose one conflicting financial value or merge two payments.
- A successful sync returns a server record ID/version and changes local status to **Synced**.

## 8. Security and privacy requirements

- HTTPS for all network traffic.
- Backend-only Google token validation; never trust a client-supplied email without validating the token.
- Secure, revocable opaque application sessions with bounded expiry. If refresh tokens are introduced later, rotate them and detect reuse.
- Passwords are not part of Google sign-in and Paddy App must never ask for a Google password.
- Encrypt sensitive data at rest; keep secrets in a server-side secret manager/environment, never in the mobile/web bundle or repository.
- Apply rate limits to authentication, invitations, exports, and sync endpoints.
- Log security events without logging OAuth tokens, secrets, or unnecessary personal/financial details.
- Provide account sign-out, session revocation, workspace member removal, data export, and documented account deletion.
- Minimize personal data and explain what is stored, why, and who in a shared workspace can see it.

## 9. Acceptance tests before release

### Identity
- Google sign-in creates one Paddy App user and repeat sign-in resolves to the same user.
- Invalid, expired, wrong-audience, or tampered ID tokens are rejected.
- Changing the displayed email does not accidentally create or merge identities.

### Isolation and permissions
- User A cannot read, update, export, search, or sync User B's private workspace records.
- A staff member cannot perform owner-only actions.
- Removing a member immediately revokes access, including API and sync access.
- Guessing another workspace or record ID never bypasses authorization.

### Data durability
- A transaction saved on one device appears after the same authorized user signs in on another.
- Backup restore reproduces records and audit history.
- Repeated sync retries do not duplicate a payment or purchase.
- Offline edits and conflicts remain visible and recoverable.
- Financial totals are recalculated and validated deterministically on the server.

## 10. Delivery sequence

1. Choose the backend framework and production database; define migrations.
2. Implement Google sign-in and backend token validation.
3. Implement users, workspaces, memberships, roles, and server-side authorization.
4. Move core trader and farmer records into workspace-scoped persistent storage.
5. Add audit history, export, backup, and tested restore.
6. Add local offline storage, idempotent sync, and conflict resolution.
7. Run isolation, security, recovery, and low-connectivity acceptance tests before public release.

**Release rule:** Gmail sign-in is not complete merely because a Google button appears. It is complete only when backend identity validation, workspace authorization, persistent cloud storage, cross-device retrieval, and isolation tests all pass.


## 11. Implemented authentication boundary (feature branch)

The current implementation adds:

- `POST /auth/google`: verifies a Google ID token on the backend, provisions or finds the local account by the stable Google `sub`, and issues a cryptographically random opaque bearer session.
- `GET /auth/me`: resolves the account and returns only its active workspace memberships from the bearer session.
- `POST /auth/workspace`: creates the first farmer, trader, or mixed workspace for the authenticated account and assigns its owner membership.
- `POST /auth/logout`: revokes the current session only.
- `auth_sessions`: stores SHA-256 token digests, a 30-day expiry, last-use and revocation timestamps; raw bearer tokens are never persisted.
- Restricted `SECURITY DEFINER` functions in `app_private` perform the narrowly scoped identity/session/workspace operations needed before a user RLS context exists. They do not accept a client-supplied user ID.

### Database deployment requirements

- Apply migrations using a trusted migration owner that can bypass forced row-level security. Do not run schema migrations using the normal application credential.
- The API runtime credential must be private to the backend process. Never embed it in Android, browser, or desktop client code.
- Grant the runtime role `USAGE` on schema `app_private` and `EXECUTE` only on the four `app_private.auth_*` functions. Do not grant runtime clients direct access to `auth_sessions`.
- Keep the runtime role non-owner and without `BYPASSRLS`; business-data access must use the verified user/workspace context and row-level policies.
- Do not grant these functions to `PUBLIC`. Provision grants explicitly for the deployed backend role.
- Authentication endpoints must be served over HTTPS and protected by edge/application rate limits before public deployment.

Example deployment grants (replace `paddy_api` with the private backend database role):

```sql
GRANT USAGE ON SCHEMA app_private TO paddy_api;
GRANT EXECUTE ON FUNCTION app_private.auth_login_google(TEXT, TEXT, TEXT, TIMESTAMPTZ) TO paddy_api;
GRANT EXECUTE ON FUNCTION app_private.auth_session_user(TEXT) TO paddy_api;
GRANT EXECUTE ON FUNCTION app_private.auth_logout(TEXT) TO paddy_api;
GRANT EXECUTE ON FUNCTION app_private.auth_create_workspace(TEXT, TEXT, TEXT) TO paddy_api;
GRANT EXECUTE ON FUNCTION app_private.auth_list_workspaces(TEXT) TO paddy_api;
REVOKE ALL ON TABLE public.auth_sessions FROM paddy_api;
```

The Flutter app now includes the Google sign-in screen, secure on-device session storage, session restoration, logout, first-workspace setup, and server-scoped workspace listing. This is still not release-ready: Google OAuth project credentials and Android signing configuration must be supplied, invitation acceptance and session renewal are not implemented, and full role-aware business API authorization still needs implementation and security testing.
