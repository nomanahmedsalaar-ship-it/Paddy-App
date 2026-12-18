# Supabase Staging Compatibility Checklist

Status: a disposable Supabase project has been created by the project owner. No repository migration has been run against it.

This checklist is for a disposable Supabase staging project. It does not authorize running migrations against production data.

## Repository baseline reviewed

The repository currently contains these migration files:

1. `0001_core_schema.sql`
2. `0002_trader_ledger.sql`
3. `0003_stock_movements.sql`

**Blocking repository inconsistency:** `tests/test_database_migration.py` also attempts to read and apply `0004_audit_and_sync.sql` and `0005_sync_integrity.sql`, but those two files are not present at the reviewed branch. The test therefore cannot complete as written. The database architecture document describes features from those missing migrations, but that documentation does not substitute for the SQL files.

The existing test covers workspace RLS, journal balancing, payment allocation limits, stock movement integrity, composite workspace foreign keys, and—through the missing migration references—device revocation, sync idempotency, and audit immutability. Those latter checks cannot run until the missing migrations are restored or the test is corrected.

## Important constraints discovered

- The integration test expects a fresh database: the migrations create tables, functions, policies, and triggers without an application-level migration history or repeat-run guard. Do not run it against a database containing existing Paddy App objects.
- The test creates a database role named `paddy_app_test` using `CREATE ROLE`. The staging database's administrative connection must be allowed to create roles. If Supabase restricts this operation for the chosen connection/role, record the exact error and adapt the test harness to a supported, pre-provisioned role; do not weaken RLS coverage.
- The test currently grants table privileges to `paddy_app_test` but does not yet prove the final production runtime role has no table ownership or `BYPASSRLS`. That must be a separate acceptance check.
- Migrations use `pgcrypto`, PostgreSQL functions/triggers, row-level security, and a `security_invoker` view. Confirm extension availability/schema, function and view behavior, grants, and supported PostgreSQL version on the selected Supabase project.
- RLS tenant context is read from `app.current_user_id` and `app.current_workspace_id` via `current_setting(..., TRUE)`. Context must be set transaction-locally by the trusted FastAPI backend after membership authorization. Never accept either setting directly from mobile/client input.
- The current integration test changes tenant context within one transaction and checks some cross-workspace access. It does not yet prove context cannot leak across reused pooled connections. Add a pool-reuse test before production use.
- Use a direct or session-mode database connection for migration administration where required. Do not run migration DDL through a transaction-mode pooler unless Supabase explicitly documents support for the exact operation. Test the FastAPI runtime connection mode separately.

## Staging execution sequence

1. Create a disposable Supabase project in the intended region and record its PostgreSQL version and connection modes.
2. Use the direct/session administrative connection for migration execution. Keep credentials in the secret store; never commit them or paste them into source files.
3. Do not apply migrations yet. First reconcile the missing 0004/0005 migration files with the test and architecture docs, then review the exact migration set.
4. After the migration set is complete and locally green, confirm the target is empty or disposable and apply the verified migrations in order, once.
5. Run the repository's PostgreSQL integration test with `DATABASE_URL` pointing only to that disposable project:
   `python -m pytest -q tests/test_database_migration.py`
6. Capture the test exit code and full failing test output. A skipped test is not a pass.
7. Inspect RLS state for every workspace-scoped table: RLS enabled, FORCE RLS enabled, and expected policies present.
8. Inspect the actual FastAPI runtime role: it must not own protected tables and must not have `BYPASSRLS`. Verify required grants without granting broad administrative privileges.
9. Test transaction-local user/workspace context with the exact connection/pooler mode planned for FastAPI. Reuse connections across two different users/workspaces and prove no context or data visibility crosses requests.
10. Test negative cases: missing context, inactive membership, wrong workspace, guessed UUIDs, revoked device, and cross-workspace child/parent references.
11. Test backup and restore into a separate disposable project/database and rerun the integration suite.

## Required evidence to record

- Supabase project identifier (never secrets), region, PostgreSQL version, and connection mode.
- Migration execution result and timestamps.
- Integration test command, exit code, passed/failed/skipped counts, and relevant logs.
- RLS table/policy inventory and runtime-role attributes.
- Pool-reuse isolation results.
- Backup/restore result.
- Any compatibility changes, each covered by a regression test.

## Stop conditions

Stop and do not connect the app or enable customer data if any migration fails, any test is skipped or fails, any workspace isolation test fails, the runtime role can bypass RLS, transaction context leaks across pooled requests, or restore has not been demonstrated.

## Scope boundaries

This checklist does not switch authentication to Supabase Auth, expose PostgREST to the mobile app, introduce Supabase Storage/Realtime, or change the offline sync protocol. The intended first architecture remains Flutter → FastAPI → PostgreSQL on Supabase.
