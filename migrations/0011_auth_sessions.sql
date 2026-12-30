-- Revocable opaque application sessions. Raw bearer tokens are never stored.
BEGIN;

CREATE TABLE auth_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash CHAR(64) NOT NULL UNIQUE
        CHECK (token_hash ~ '^[0-9a-f]{64}$'),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    last_used_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,
    user_agent TEXT,
    CONSTRAINT ck_auth_session_expiry CHECK (expires_at > created_at),
    CONSTRAINT ck_auth_session_user_agent_length
        CHECK (user_agent IS NULL OR length(user_agent) <= 512)
);

CREATE INDEX ix_auth_sessions_user_active
    ON auth_sessions(user_id, expires_at)
    WHERE revoked_at IS NULL;
CREATE INDEX ix_auth_sessions_expiry
    ON auth_sessions(expires_at);

-- Session rows are accessed only by the trusted backend database role.
-- Do not grant these privileges to end-user/client roles.
REVOKE ALL ON auth_sessions FROM PUBLIC;

COMMIT;
