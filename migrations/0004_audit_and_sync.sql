-- Paddy App audit trail and offline sync foundation, migration 0004.
-- Apply after 0001_core_schema.sql, 0002_trader_ledger.sql and 0003_stock_movements.sql.
BEGIN;

CREATE TABLE devices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    label TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_seen_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,
    CONSTRAINT uq_devices_id_user UNIQUE (id, user_id)
);

CREATE INDEX ix_devices_user_active
    ON devices(user_id, last_seen_at DESC) WHERE revoked_at IS NULL;

ALTER TABLE devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE devices FORCE ROW LEVEL SECURITY;
CREATE POLICY devices_self_access ON devices
    FOR ALL
    USING (user_id = app_private.current_user_id())
    WITH CHECK (user_id = app_private.current_user_id());

CREATE TABLE sync_operations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    device_id UUID NOT NULL,
    client_operation_id UUID NOT NULL,
    operation_type TEXT NOT NULL CHECK (
        operation_type IN ('create', 'update', 'confirm', 'reverse')
    ),
    entity_type TEXT NOT NULL CHECK (length(trim(entity_type)) > 0),
    entity_id UUID,
    payload JSONB NOT NULL DEFAULT '{}'::jsonb
        CHECK (jsonb_typeof(payload) = 'object'),
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'accepted', 'rejected', 'conflict')),
    result JSONB NOT NULL DEFAULT '{}'::jsonb
        CHECK (jsonb_typeof(result) = 'object'),
    error_code TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    processed_at TIMESTAMPTZ,
    CONSTRAINT uq_sync_client_operation
        UNIQUE (workspace_id, device_id, client_operation_id),
    CONSTRAINT fk_sync_device_owner
        FOREIGN KEY (device_id, user_id) REFERENCES devices(id, user_id)
        ON DELETE RESTRICT,
    CONSTRAINT ck_sync_processed_state CHECK (
        (status = 'pending' AND processed_at IS NULL)
        OR (status <> 'pending' AND processed_at IS NOT NULL)
    )
);

CREATE INDEX ix_sync_operations_workspace_status
    ON sync_operations(workspace_id, status, created_at);
CREATE INDEX ix_sync_operations_user_created
    ON sync_operations(workspace_id, user_id, created_at DESC);

ALTER TABLE sync_operations ENABLE ROW LEVEL SECURITY;
ALTER TABLE sync_operations FORCE ROW LEVEL SECURITY;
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
    );

CREATE TABLE audit_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    actor_user_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    entity_type TEXT NOT NULL CHECK (length(trim(entity_type)) > 0),
    entity_id UUID NOT NULL,
    action TEXT NOT NULL CHECK (
        action IN (
            'create', 'update', 'confirm', 'reverse',
            'permission_change', 'member_remove', 'export', 'delete'
        )
    ),
    before_data JSONB,
    after_data JSONB,
    request_id UUID,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_audit_before_object CHECK (
        before_data IS NULL OR jsonb_typeof(before_data) = 'object'
    ),
    CONSTRAINT ck_audit_after_object CHECK (
        after_data IS NULL OR jsonb_typeof(after_data) = 'object'
    )
);

CREATE INDEX ix_audit_events_workspace_time
    ON audit_events(workspace_id, occurred_at DESC);
CREATE INDEX ix_audit_events_entity
    ON audit_events(workspace_id, entity_type, entity_id, occurred_at DESC);

ALTER TABLE audit_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_events FORCE ROW LEVEL SECURITY;
CREATE POLICY audit_events_member_access ON audit_events
    FOR SELECT
    USING (
        workspace_id = app_private.current_workspace_id()
        AND EXISTS (
            SELECT 1 FROM workspace_members wm
            WHERE wm.workspace_id = audit_events.workspace_id
              AND wm.user_id = app_private.current_user_id()
              AND wm.status = 'active'
        )
    );
CREATE POLICY audit_events_backend_insert ON audit_events
    FOR INSERT
    WITH CHECK (
        workspace_id = app_private.current_workspace_id()
        AND actor_user_id = app_private.current_user_id()
        AND EXISTS (
            SELECT 1 FROM workspace_members wm
            WHERE wm.workspace_id = audit_events.workspace_id
              AND wm.user_id = app_private.current_user_id()
              AND wm.status = 'active'
        )
    );

CREATE FUNCTION app_private.reject_audit_event_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $audit$
BEGIN
    RAISE EXCEPTION 'Audit events are append-only'
        USING ERRCODE = '55000';
END;
$audit$;

CREATE TRIGGER audit_events_are_immutable
BEFORE UPDATE OR DELETE ON audit_events
FOR EACH ROW EXECUTE FUNCTION app_private.reject_audit_event_mutation();

COMMIT;
