-- Paddy App application sessions, migration 0007.
-- Apply after 0001_core_schema.sql. Session hashes are not bearer credentials.
BEGIN;

CREATE TABLE app_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash BYTEA NOT NULL UNIQUE CHECK (octet_length(token_hash) = 32),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ,
    user_agent TEXT,
    CONSTRAINT ck_app_session_expiry CHECK (expires_at > created_at)
);

CREATE INDEX ix_app_sessions_user_active
    ON app_sessions(user_id, expires_at DESC)
    WHERE revoked_at IS NULL;

ALTER TABLE app_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE app_sessions FORCE ROW LEVEL SECURITY;

-- The backend must look up a session by its SHA-256 digest before it knows
-- the authenticated user. Only non-replayable hashes and user IDs are exposed.
CREATE FUNCTION app_private.current_session_token_hash()
RETURNS BYTEA
LANGUAGE SQL STABLE
SET search_path = pg_catalog, public, app_private
AS $$
    SELECT decode(
        NULLIF(current_setting('app.current_session_token_hash', TRUE), ''),
        'hex'
    )
$$;

CREATE POLICY app_sessions_digest_lookup ON app_sessions
    FOR SELECT
    USING (token_hash = app_private.current_session_token_hash());

CREATE POLICY app_sessions_insert_self ON app_sessions
    FOR INSERT WITH CHECK (user_id = app_private.current_user_id());

CREATE POLICY app_sessions_revoke_self ON app_sessions
    FOR UPDATE
    USING (user_id = app_private.current_user_id())
    WITH CHECK (user_id = app_private.current_user_id());

COMMIT;
