-- Paddy App application sessions, migration 0006.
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

-- Session lookup is by a SHA-256 digest of a 256-bit random bearer token.
-- The digest cannot be replayed as the bearer token. The API role needs SELECT
-- by digest before it knows the user context; it receives no raw tokens.
-- Writes are performed only by the backend after Google token verification.
REVOKE ALL ON app_sessions FROM PUBLIC;

COMMIT;
