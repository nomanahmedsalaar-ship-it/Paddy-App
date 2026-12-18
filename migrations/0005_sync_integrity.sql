-- Paddy App hardening for device revocation and sync operation integrity, migration 0005.
-- Apply after 0004_audit_and_sync.sql.
BEGIN;

CREATE FUNCTION app_private.guard_device_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $device$
BEGIN
    IF NEW.id <> OLD.id OR NEW.user_id <> OLD.user_id THEN
        RAISE EXCEPTION 'Device identity and ownership are immutable'
            USING ERRCODE = '55000';
    END IF;

    IF OLD.revoked_at IS NOT NULL AND NEW.revoked_at IS DISTINCT FROM OLD.revoked_at THEN
        RAISE EXCEPTION 'A revoked device cannot be reactivated'
            USING ERRCODE = '55000';
    END IF;

    RETURN NEW;
END;
$device$;

CREATE TRIGGER devices_identity_and_revocation_guard
BEFORE UPDATE ON devices
FOR EACH ROW EXECUTE FUNCTION app_private.guard_device_mutation();

CREATE FUNCTION app_private.guard_sync_operation_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $sync$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'Sync operation history cannot be deleted'
            USING ERRCODE = '55000';
    END IF;

    IF NEW.id <> OLD.id
       OR NEW.workspace_id <> OLD.workspace_id
       OR NEW.user_id <> OLD.user_id
       OR NEW.device_id <> OLD.device_id
       OR NEW.client_operation_id <> OLD.client_operation_id
       OR NEW.operation_type <> OLD.operation_type
       OR NEW.entity_type <> OLD.entity_type
       OR NEW.entity_id IS DISTINCT FROM OLD.entity_id
       OR NEW.payload <> OLD.payload
       OR NEW.created_at <> OLD.created_at THEN
        RAISE EXCEPTION 'Sync operation identity and payload are immutable'
            USING ERRCODE = '55000';
    END IF;

    IF OLD.status <> 'pending' THEN
        RAISE EXCEPTION 'A processed sync operation is immutable'
            USING ERRCODE = '55000';
    END IF;

    IF NEW.status NOT IN ('accepted', 'rejected', 'conflict') THEN
        RAISE EXCEPTION 'Pending sync operation must transition to a terminal state'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$sync$;

CREATE TRIGGER sync_operations_integrity_guard
BEFORE UPDATE OR DELETE ON sync_operations
FOR EACH ROW EXECUTE FUNCTION app_private.guard_sync_operation_mutation();

DROP POLICY sync_operations_member_access ON sync_operations;
CREATE POLICY sync_operations_member_access ON sync_operations
    FOR ALL
    USING (
        workspace_id = app_private.current_workspace_id()
        AND user_id = app_private.current_user_id()
        AND EXISTS (
            SELECT 1 FROM workspace_members wm
            WHERE wm.workspace_id = sync_operations.workspace_id
              AND wm.user_id = app_private.current_user_id()
              AND wm.status = 'active'
        )
        AND EXISTS (
            SELECT 1 FROM devices d
            WHERE d.id = sync_operations.device_id
              AND d.user_id = sync_operations.user_id
              AND d.revoked_at IS NULL
        )
    )
    WITH CHECK (
        workspace_id = app_private.current_workspace_id()
        AND user_id = app_private.current_user_id()
        AND EXISTS (
            SELECT 1 FROM workspace_members wm
            WHERE wm.workspace_id = sync_operations.workspace_id
              AND wm.user_id = app_private.current_user_id()
              AND wm.status = 'active'
        )
        AND EXISTS (
            SELECT 1 FROM devices d
            WHERE d.id = sync_operations.device_id
              AND d.user_id = sync_operations.user_id
              AND d.revoked_at IS NULL
        )
    );

COMMIT;
