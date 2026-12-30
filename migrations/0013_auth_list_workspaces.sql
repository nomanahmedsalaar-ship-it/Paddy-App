-- Resolve the active workspaces for a bearer session without exposing
-- session-table access or trusting client-supplied user/workspace IDs.
BEGIN;

CREATE OR REPLACE FUNCTION app_private.auth_list_workspaces(p_token_hash TEXT)
RETURNS TABLE(workspace_id UUID, name TEXT, workspace_type TEXT, role TEXT)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, app_private
AS $$
DECLARE
    v_user_id UUID;
BEGIN
    SELECT su.user_id INTO v_user_id
      FROM app_private.auth_session_user(p_token_hash) su;
    IF v_user_id IS NULL THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT w.id, w.name, w.workspace_type, wm.role
      FROM public.workspace_members wm
      JOIN public.workspaces w ON w.id = wm.workspace_id
     WHERE wm.user_id = v_user_id
       AND wm.status = 'active'
       AND w.deleted_at IS NULL
     ORDER BY w.created_at, w.id;
END;
$$;

REVOKE ALL ON FUNCTION app_private.auth_list_workspaces(TEXT) FROM PUBLIC;

COMMIT;
