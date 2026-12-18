# Supabase Adoption Plan

**Status:** Staged adoption plan. A disposable Supabase project has now been provisioned by the project owner; no Paddy App migration or production data has been applied.

## Decision

Adopt Supabase first as **managed PostgreSQL infrastructure**, while retaining the Paddy App FastAPI backend as the only public application API.

Do not migrate authentication to Supabase Auth in the first phase. Keep the existing Google OpenID Connect verification and Paddy App-owned session contract until the backend session lifecycle is implemented and tested. Revisit Supabase Auth as a separate decision after comparing identity mapping, session refresh/revocation, and RLS integration.

This minimizes simultaneous changes to database hosting, authentication, and mobile behavior.

## Current repository facts

- The backend depends on FastAPI and psycopg and already uses PostgreSQL migrations.
- The repository currently contains migrations 0001–0003 for core workspace data, trader ledger, and stock movements. The integration test references 0004 and 0005, but those SQL files are currently missing from the reviewed branch; this is a blocking repository inconsistency.
- Workspace policies use `app_private.current_user_id()` and `app_private.current_workspace_id()`.
- Google token verification exists, but the verifier does not create Paddy App sessions or authorize workspaces.
- The Google sign-in API contract is documented separately; its endpoint and session lifecycle are not yet implemented.
- The mobile app and sync HTTP service are not production-ready. Supabase Realtime does not replace the planned idempotent offline-sync protocol.

## Target architecture (phase 1)

1. Flutter app communicates only with the Paddy App FastAPI API over HTTPS.
2. FastAPI verifies Google ID tokens, resolves the Paddy App user, issues Paddy App sessions, and authorizes workspace membership.
3. FastAPI connects to Supabase-hosted PostgreSQL using a server-side database credential.
4. PostgreSQL remains the source of truth for financial, inventory, audit, and sync records.
5. Supabase Storage and Realtime remain disabled/not used until a concrete tested feature requires them.
6. The mobile application never contains a database password, Supabase service-role key, or other privileged server secret.

## Security and RLS rules

- Keep RLS enabled and forced on all tenant-scoped tables.
- The API derives user and workspace IDs from its verified session and database membership; it never trusts identity, role, or workspace claims supplied in request JSON.
- Set transaction-local database context only after server-side authorization. Clear it automatically at transaction end; never use persistent session-level context with pooled connections.
- Use a dedicated restricted database role that does not own protected tables and does not have BYPASSRLS. Do not use the Supabase service-role credential as the normal application role.
- Keep database credentials server-side, rotate them, and separate staging and production projects.
- Treat the current custom GUC RLS context as defense against accidental cross-tenant queries within the trusted API boundary. It is not a substitute for verifying the API session; a database credential capable of setting arbitrary context must never be exposed to clients.
- Test read, insert, update, delete, nested foreign-key, report, export, and sync isolation against the hosted staging database.
- Do not expose PostgREST/table access directly to anonymous or authenticated mobile clients in phase 1.

## Compatibility assessment before provisioning

Run these checks against a disposable Supabase staging project before selecting it for production:

1. Reconcile the missing migration files 0004/0005 with the integration test and architecture documentation. Do not apply the current migration set to staging until this mismatch is resolved.
2. Verify required PostgreSQL extensions and privileges, including UUID generation and any extension used by citext or other schema objects.
3. Verify schema ownership, function ownership, trigger creation, grants, and RLS FORCE behavior under Supabase's managed roles.
4. Run the complete PostgreSQL integration suite against staging, including workspace isolation, balanced journals, allocation limits, stock immutability, sync idempotency, device revocation, and append-only audit history.
5. Confirm the app role is not a table owner and cannot bypass RLS.
6. Exercise transaction-local context with pooled connections to prove no user/workspace context leaks between requests.
7. Test connection limits, TLS, pooler mode, migration connection mode, and API behavior after transient database disconnects.
8. Perform a backup restore into a separate staging database and verify business data plus audit/sync history.

A successful migration alone is not acceptance. The full test suite and isolation checks must pass.

## Delivery phases

### Phase 0 — architecture and secrets (no live changes)
- Keep this plan and the existing Google sign-in API contract aligned.
- Define staging/production environment variables without committing values.
- Record required database roles, connection mode, backup policy, and restore procedure.

### Phase 1 — staging compatibility
- A disposable Supabase project is now available; keep it empty until the repository migration mismatch is resolved.
- Restore or deliberately remove the missing 0004/0005 references, then review the complete migration sequence.
- Run the PostgreSQL integration test locally against a fresh disposable PostgreSQL database before pointing it at Supabase.
- Apply the verified migration sequence to Supabase staging and run compatibility tests in a dedicated branch.
- Never point customer builds or production data at this project.

### Phase 2 — backend connection
- Add explicit environment-based PostgreSQL configuration and safe connection/pool lifecycle.
- Add health checks that reveal availability but never disclose connection strings or secrets.
- Keep all data access behind FastAPI; do not ship privileged credentials to Flutter.
- Test connection loss, retry boundaries, and transaction rollback behavior.

### Phase 3 — authentication and authorization
- Complete the Paddy App Google sign-in endpoint and session lifecycle from the existing API contract.
- Resolve users by Google provider subject, never email-only matching.
- Derive active workspace membership and role from the database.
- Bind authenticated identity/workspace context transaction-locally for each API request.
- Add cross-user, cross-workspace, revoked-session, and removed-member tests.

### Phase 4 — production readiness decision
Production adoption is blocked until:
- all migrations apply cleanly to a fresh database;
- full PostgreSQL integration tests pass;
- RLS isolation tests pass with the actual restricted API role;
- session expiry, refresh, and revocation pass;
- backup restoration is demonstrated;
- secrets, monitoring, connection limits, and incident/recovery procedures are documented;
- an explicit data migration and rollback plan exists if moving an existing database.

## Supabase Auth decision (deferred)

Supabase Auth may later replace the custom Paddy App session issuer, but only after a focused design review. That change must define:
- Google provider configuration and redirect/deep-link handling for Android and iOS;
- mapping from Supabase `auth.users.id` to Paddy App `users` and `auth_identities`;
- JWT issuer, audience, signature, expiry, and key-rotation verification in FastAPI;
- safe role/workspace claim handling and RLS policy design;
- refresh, logout, revocation, account linking, and deleted/disabled-user behavior;
- tests proving no workspace access is granted from an email match or client-supplied claim.

Do not run two independent session systems in parallel without an explicit migration design.

## Non-goals

- No production database migration in this plan.
- No secrets or credentials in Git.
- No direct mobile-to-database access.
- No replacement of the offline sync protocol with Realtime.
- No claim that backup, restore, storage, or authentication features are implemented merely because Supabase offers them.

## Acceptance outcome

Supabase is approved for production only if the hosted staging environment passes the same financial-integrity, workspace-isolation, audit-immutability, and offline-sync tests as the current PostgreSQL baseline, plus a verified backup restore. Otherwise retain the existing PostgreSQL deployment path and address the incompatibility first.
