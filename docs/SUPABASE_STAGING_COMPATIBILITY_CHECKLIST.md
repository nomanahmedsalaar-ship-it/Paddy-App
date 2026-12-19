# Supabase Staging Compatibility Checklist

Status: a disposable Supabase project has been created by the project owner. No repository migration has been run against it. Project ref: `rhbzeyflnkgvqpmuvhjt`; region: `eu-west-1` (Ireland).

This checklist is for a disposable Supabase staging project. It does not authorize running migrations against production data.

## Repository baseline reviewed

The repository contains all six migration files: `0001_core_schema.sql` through `0006_function_search_path.sql`. The integration test applies all six and covers workspace RLS, journal balancing, payment allocation limits, stock movement integrity, composite workspace foreign keys, device revocation, sync idempotency, and audit immutability. An earlier file-lookup error incorrectly reported migrations 0004 and 0005 as missing; that report is superseded.

## Important constraints discovered

- The integration test expects a fresh database: the migrations create tables, functions, policies, and triggers without an application-level migration history or repeat-run guard. Do not run it against a database containing existing Paddy App objects.
- The test creates a database role named `paddy_app_test` using `CREATE ROLE`. The staging database's administrative connection must be allowed to create roles. If Supabase restricts this operation for the chosen connection/role, record the exact error and adapt the test harness to a supported, pre-provisioned role; do not weaken RLS coverage.
- The test currently grants table privileges to `paddy_app_test` but does not yet prove the final production runtime role has no table ownership or `BYPASSRLS`. That must be a separate acceptance check.
- Migrations use `pgcrypto`, PostgreSQL functions/triggers, row-level security, and a `security_invoker` view. Confirm extension availability/schema, function and view behavior, grants, and supported PostgreSQL version on the selected Supabase project.
- RLS tenant context is read from `app.current_user_id` and `app.current_workspace_id` via `current_setting(..., TRUE)`. Context must be set transaction-locally by the trusted FastAPI backend after membership authorization. Never accept either setting directly from mobile/client input.
- The integration test applies migration 0006, which hardens function search paths. It also reuses the same physical connection across transactions and asserts the transaction-local workspace context is cleared before a different user/workspace request. CI run #116 passed the current integration test against PostgreSQL 16. Migration 0006 is now included in the staging test sequence.
- Use a direct or session-mode database connection for migration administration where required. Do not run migration DDL through a transaction-mode pooler unless Supabase explicitly documents support for the exact operation. Test the FastAPI runtime connection mode separately.

## Guarded GitHub Actions staging run

A manual workflow is available at `.github/workflows/supabase-staging.yml`.

Before dispatching it:
- Add the Supabase staging connection string as the repository Actions secret `SUPABASE_STAGING_DATABASE_URL`. Never commit it or paste it into chat.
- Use the direct database connection or a session-mode pooler connection; do not use a transaction-mode pooler for this migration test.
- Confirm the target database is empty and disposable. The test creates schema objects and a role; it is not a repeatable migration runner for an already-migrated database.
- In GitHub Actions, manually run **Supabase Staging Compatibility** and explicitly check the disposable-database confirmation input.

The workflow fails before test execution if the secret is missing or the confirmation is not selected. Creating the workflow does not mean a hosted staging test has run.

## Staging execution sequence

1. Create a disposable Supabase project in the intended region and record its PostgreSQL version and connection modes.
2. Use the direct/session administrative connection for migration execution. Keep credentials in the secret store; never commit them or paste them into source files.
3. Confirm the target is empty or disposable. Apply migrations 0001 through 0006 in order, once.
4. Run the repository's PostgreSQL integration test with `DATABASE_URL` pointing only to that disposable project:
   `python -m pytest -q tests/test_database_migration.py`
5. Capture the test exit code and full failing test output. A skipped test is not a pass.
6. Inspect RLS state for every workspace-scoped table: RLS enabled, FORCE RLS enabled, and expected policies present.
7. Inspect the actual FastAPI runtime role: it must not own protected tables and must not have `BYPASSRLS`. Verify required grants without granting broad administrative privileges.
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
