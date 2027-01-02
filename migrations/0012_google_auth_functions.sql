-- Trusted, narrowly-scoped auth operations. Functions are owned by the
-- migration role (which must be a trusted BYPASSRLS migration owner).
-- Runtime API roles receive EXECUTE only; clients never receive DB credentials.
BEGIN;

CREATE OR REPLACE FUNCTION app_private.auth_login_google(
    p_subject TEXT,
    p_email TEXT,
    p_token_hash TEXT,
    p_expires_at TIMESTAMPTZ
)
RETURNS TABLE(user_id UUID, email TEXT, is_new BOOLEAN, needs_workspace_setup BOOLEAN)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, app_private
AS $$
DECLARE
    v_user_id UUID;
    v_status TEXT;
    v_is_new BOOLEAN := FALSE;
BEGIN
    IF p_subject IS NULL OR length(trim(p_subject)) = 0
       OR length(p_subject) > 255
       OR p_email IS NULL OR length(trim(p_email)) = 0
       OR length(p_email) > 320
       OR p_token_hash !~ '^[0-9a-f]{64}$'
       OR p_expires_at <= now()
       OR p_expires_at > now() + interval '31 days' THEN
        RAISE EXCEPTION 'invalid authentication request'
            USING ERRCODE = '22023';
    END IF;

    PERFORM pg_advisory_xact_lock(hashtextextended('google:' || p_subject, 0));

    SELECT ai.user_id, u.status
      INTO v_user_id, v_status
      FROM public.auth_identities ai
      JOIN public.users u ON u.id = ai.user_id
     WHERE ai.provider = 'google'
       AND ai.provider_subject = p_subject
     FOR UPDATE OF u;

    IF v_user_id IS NULL THEN
        INSERT INTO public.users (last_login_at) VALUES (now()) RETURNING id INTO v_user_id;
        INSERT INTO public.auth_identities
            (user_id, provider, provider_subject, email, email_verified)
        VALUES (v_user_id, 'google', p_subject, lower(trim(p_email)), TRUE);
        v_is_new := TRUE;
        v_status := 'active';
    ELSIF v_status <> 'active' THEN
        RAISE EXCEPTION 'account is not active'
            USING ERRCODE = '28000';
    ELSE
        UPDATE public.auth_identities
           SET email = lower(trim(p_email)), email_verified = TRUE
         WHERE provider = 'google' AND provider_subject = p_subject;
        UPDATE public.users SET last_login_at = now(), updated_at = now()
         WHERE id = v_user_id;
    END IF;

    INSERT INTO public.auth_sessions(user_id, token_hash, expires_at)
    VALUES (v_user_id, p_token_hash, p_expires_at);

    RETURN QUERY
    SELECT v_user_id, lower(trim(p_email)), v_is_new,
           NOT EXISTS (
               SELECT 1
                 FROM public.workspace_members wm
                 JOIN public.workspaces w ON w.id = wm.workspace_id
                WHERE wm.user_id = v_user_id
                  AND wm.status = 'active'
                  AND w.deleted_at IS NULL
           );
END;
$$;

CREATE OR REPLACE FUNCTION app_private.auth_session_user(p_token_hash TEXT)
RETURNS TABLE(user_id UUID, email TEXT, status TEXT)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, app_private
AS $$
BEGIN
    IF p_token_hash IS NULL OR p_token_hash !~ '^[0-9a-f]{64}$' THEN
        RETURN;
    END IF;

    RETURN QUERY
    UPDATE public.auth_sessions s
       SET last_used_at = now()
      FROM public.users u
      LEFT JOIN public.auth_identities ai
        ON ai.user_id = u.id AND ai.provider = 'google'
     WHERE s.token_hash = p_token_hash
       AND s.user_id = u.id
       AND u.status = 'active'
       AND s.revoked_at IS NULL
       AND s.expires_at > now()
    RETURNING u.id, ai.email, u.status;
END;
$$;

CREATE OR REPLACE FUNCTION app_private.auth_logout(p_token_hash TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, app_private
AS $$
DECLARE
    v_count INTEGER;
BEGIN
    IF p_token_hash IS NULL OR p_token_hash !~ '^[0-9a-f]{64}$' THEN
        RETURN FALSE;
    END IF;
    UPDATE public.auth_sessions
       SET revoked_at = now()
     WHERE token_hash = p_token_hash AND revoked_at IS NULL;
    GET DIAGNOSTICS v_count = ROW_COUNT;
    RETURN v_count = 1;
END;
$$;

CREATE OR REPLACE FUNCTION app_private.auth_create_workspace(
    p_token_hash TEXT,
    p_name TEXT,
    p_workspace_type TEXT
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, app_private
AS $$
DECLARE
    v_user_id UUID;
    v_workspace_id UUID;
BEGIN
    SELECT su.user_id INTO v_user_id
      FROM app_private.auth_session_user(p_token_hash) su;
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'invalid or expired session' USING ERRCODE = '28000';
    END IF;
    IF p_name IS NULL OR length(trim(p_name)) NOT BETWEEN 1 AND 120
       OR p_workspace_type NOT IN ('farmer', 'trader', 'mixed') THEN
        RAISE EXCEPTION 'invalid workspace details' USING ERRCODE = '22023';
    END IF;

    PERFORM pg_advisory_xact_lock(hashtextextended('workspace-setup:' || v_user_id::text, 0));
    IF EXISTS (
        SELECT 1
          FROM public.workspace_members wm
          JOIN public.workspaces w ON w.id = wm.workspace_id
         WHERE wm.user_id = v_user_id
           AND wm.status = 'active'
           AND w.deleted_at IS NULL
    ) THEN
        RAISE EXCEPTION 'workspace setup already completed'
            USING ERRCODE = '23505';
    END IF;

    INSERT INTO public.workspaces(name, workspace_type, owner_user_id)
    VALUES (trim(p_name), p_workspace_type, v_user_id)
    RETURNING id INTO v_workspace_id;

    INSERT INTO public.workspace_members
        (workspace_id, user_id, role, status, joined_at)
    VALUES (v_workspace_id, v_user_id, 'owner', 'active', now());

    RETURN v_workspace_id;
END;
$$;

REVOKE ALL ON FUNCTION app_private.auth_login_google(TEXT, TEXT, TEXT, TIMESTAMPTZ) FROM PUBLIC;
REVOKE ALL ON FUNCTION app_private.auth_session_user(TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION app_private.auth_logout(TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION app_private.auth_create_workspace(TEXT, TEXT, TEXT) FROM PUBLIC;

COMMIT;
