-- Fix function name resolution explicitly for Supabase's security linter.
-- The functions access application tables in public and helper functions in
-- app_private. pg_catalog is first so built-ins cannot be shadowed.
BEGIN;

ALTER FUNCTION app_private.current_workspace_id()
    SET search_path = pg_catalog, public, app_private;
ALTER FUNCTION app_private.current_user_id()
    SET search_path = pg_catalog, public, app_private;
ALTER FUNCTION app_private.assert_journal_entry_balanced()
    SET search_path = pg_catalog, public, app_private;
ALTER FUNCTION app_private.validate_payment_allocation()
    SET search_path = pg_catalog, public, app_private;
ALTER FUNCTION app_private.assert_payment_allocations_within_amount()
    SET search_path = pg_catalog, public, app_private;
ALTER FUNCTION app_private.validate_stock_movement()
    SET search_path = pg_catalog, public, app_private;
ALTER FUNCTION app_private.reject_stock_movement_mutation()
    SET search_path = pg_catalog, public, app_private;
ALTER FUNCTION app_private.reject_audit_event_mutation()
    SET search_path = pg_catalog, public, app_private;
ALTER FUNCTION app_private.guard_device_mutation()
    SET search_path = pg_catalog, public, app_private;
ALTER FUNCTION app_private.guard_sync_operation_mutation()
    SET search_path = pg_catalog, public, app_private;

COMMIT;
