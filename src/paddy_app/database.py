"""PostgreSQL access helpers for identity, sessions, and workspace context."""
from __future__ import annotations

import hashlib
import os
import secrets
import uuid
from datetime import UTC, datetime, timedelta

import psycopg
from psycopg.rows import dict_row


def _database_url() -> str:
    value = os.environ.get("DATABASE_URL")
    if not value:
        raise RuntimeError("DATABASE_URL is not configured")
    return value


def _connect(**kwargs: object) -> psycopg.Connection:
    """Open a connection only when its effective role cannot bypass tenant RLS."""
    connection = psycopg.connect(_database_url(), connect_timeout=3, **kwargs)
    try:
        role = connection.execute(
            """
            SELECT
                r.rolsuper OR EXISTS (
                    SELECT 1
                    FROM pg_roles AS elevated
                    WHERE (elevated.rolsuper OR elevated.rolbypassrls)
                      AND pg_has_role(r.oid, elevated.oid, 'MEMBER')
                ) AS can_bypass_rls,
                EXISTS (
                    SELECT 1
                    FROM pg_class AS c
                    JOIN pg_namespace AS n ON n.oid = c.relnamespace
                    WHERE c.relkind IN ('r', 'p')
                      AND c.relrowsecurity
                      AND pg_has_role(r.oid, c.relowner, 'MEMBER')
                      AND n.nspname NOT IN ('pg_catalog', 'information_schema')
                ) AS can_assume_rls_table_owner,
                r.rolbypassrls AS has_bypassrls_attribute
            FROM pg_roles AS r
            WHERE r.rolname = current_user
            """
        ).fetchone()
        if role is None or any(role):
            raise RuntimeError(
                "DATABASE_URL must use a restricted, non-owner, non-BYPASSRLS role"
            )
    except Exception:
        connection.close()
        raise
    return connection


def check_database() -> None:
    with _connect() as connection:
        connection.execute("SELECT 1").fetchone()


def _set_user_context(connection: psycopg.Connection, user_id: uuid.UUID) -> None:
    connection.execute(
        "SELECT set_config('app.current_user_id', %s, true)", (str(user_id),)
    )


def create_google_session(
    subject: str, email: str, user_agent: str | None = None
) -> tuple[str, uuid.UUID, datetime]:
    """Resolve immutable Google subject and issue a 7-day opaque app session."""
    user_id = uuid.uuid5(uuid.NAMESPACE_URL, f"paddy-app:google-identity:{subject}")
    raw_token = secrets.token_urlsafe(32)
    token_hash = hashlib.sha256(raw_token.encode("ascii")).digest()
    expires_at = datetime.now(UTC) + timedelta(days=7)

    with (
        _connect(row_factory=dict_row) as connection,
        connection.transaction(),
    ):
        _set_user_context(connection, user_id)
        connection.execute(
            """
            INSERT INTO users (id, preferred_locale)
            VALUES (%s, 'ur')
            ON CONFLICT (id) DO NOTHING
            """,
            (user_id,),
        )
        connection.execute(
            """
            INSERT INTO auth_identities
                (user_id, provider, provider_subject, email, email_verified)
            VALUES (%s, 'google', %s, %s, TRUE)
            ON CONFLICT (provider, provider_subject) DO UPDATE
                SET email = EXCLUDED.email, email_verified = TRUE
                WHERE auth_identities.user_id = EXCLUDED.user_id
            """,
            (user_id, subject, email),
        )
        identity = connection.execute(
            """
            SELECT user_id FROM auth_identities
            WHERE provider = 'google' AND provider_subject = %s
            """,
            (subject,),
        ).fetchone()
        if identity is None or identity["user_id"] != user_id:
            raise PermissionError("Google identity is already linked elsewhere")

        user = connection.execute(
            "SELECT status FROM users WHERE id = %s", (user_id,)
        ).fetchone()
        if user is None or user["status"] != "active":
            raise PermissionError("Paddy App account is not active")

        connection.execute(
            """
            INSERT INTO app_sessions (user_id, token_hash, expires_at, user_agent)
            VALUES (%s, %s, %s, %s)
            """,
            (user_id, token_hash, expires_at, (user_agent or "")[:300] or None),
        )
    return raw_token, user_id, expires_at


def get_session_user(raw_token: str) -> uuid.UUID | None:
    """Resolve a non-expired, non-revoked opaque session token."""
    digest = hashlib.sha256(raw_token.encode("ascii")).digest()
    with (
        _connect(row_factory=dict_row) as connection,
        connection.transaction(),
    ):
        connection.execute(
            "SELECT set_config('app.current_session_token_hash', %s, true)",
            (digest.hex(),),
        )
        row = connection.execute(
            """
            SELECT user_id FROM app_sessions
            WHERE token_hash = %s AND revoked_at IS NULL AND expires_at > now()
            """,
            (digest,),
        ).fetchone()
    return uuid.UUID(str(row["user_id"])) if row else None


def revoke_session(raw_token: str, user_id: uuid.UUID) -> None:
    """Revoke only the caller's own session."""
    digest = hashlib.sha256(raw_token.encode("ascii")).digest()
    with _connect() as connection, connection.transaction():
        _set_user_context(connection, user_id)
        connection.execute(
            """
            UPDATE app_sessions SET revoked_at = now()
            WHERE token_hash = %s AND user_id = %s AND revoked_at IS NULL
            """,
            (digest, user_id),
        )


def list_user_workspaces(user_id: uuid.UUID) -> list[dict[str, str]]:
    """List active memberships only; fetch workspace data after selection."""
    with (
        _connect(row_factory=dict_row) as connection,
        connection.transaction(),
    ):
        _set_user_context(connection, user_id)
        rows = connection.execute(
            """
            SELECT workspace_id, role FROM workspace_members
            WHERE user_id = %s AND status = 'active'
            ORDER BY joined_at NULLS LAST, created_at
            """,
            (user_id,),
        ).fetchall()
    return [
        {"workspace_id": str(row["workspace_id"]), "role": row["role"]}
        for row in rows
    ]


def get_workspace_for_user(
    user_id: uuid.UUID, workspace_id: uuid.UUID
) -> dict[str, str] | None:
    """Return workspace details only when active membership passes RLS."""
    with (
        _connect(row_factory=dict_row) as connection,
        connection.transaction(),
    ):
        _set_user_context(connection, user_id)
        connection.execute(
            "SELECT set_config('app.current_workspace_id', %s, true)",
            (str(workspace_id),),
        )
        row = connection.execute(
            """
            SELECT w.id, w.name, w.workspace_type, w.default_currency, wm.role
            FROM workspaces w
            JOIN workspace_members wm ON wm.workspace_id = w.id
            WHERE w.id = %s AND wm.user_id = %s AND wm.status = 'active'
            """,
            (workspace_id, user_id),
        ).fetchone()
    if row is None:
        return None
    return {
        "workspace_id": str(row["id"]),
        "name": row["name"],
        "workspace_type": row["workspace_type"],
        "currency": row["default_currency"],
        "role": row["role"],
    }


def create_workspace_for_user(
    user_id: uuid.UUID, name: str, workspace_type: str
) -> dict[str, str]:
    """Create a workspace and its owner membership atomically."""
    workspace_id = uuid.uuid4()
    with (
        _connect(row_factory=dict_row) as connection,
        connection.transaction(),
    ):
        _set_user_context(connection, user_id)
        connection.execute(
            "SELECT set_config('app.current_workspace_id', %s, true)",
            (str(workspace_id),),
        )
        connection.execute(
            """
            INSERT INTO workspaces (id, name, workspace_type, owner_user_id)
            VALUES (%s, %s, %s, %s)
            """,
            (workspace_id, name, workspace_type, user_id),
        )
        connection.execute(
            """
            INSERT INTO workspace_members
                (workspace_id, user_id, role, status, joined_at)
            VALUES (%s, %s, 'owner', 'active', now())
            """,
            (workspace_id, user_id),
        )
        row = connection.execute(
            """
            SELECT id, name, workspace_type, default_currency
            FROM workspaces WHERE id = %s
            """,
            (workspace_id,),
        ).fetchone()
    return {
        "workspace_id": str(row["id"]),
        "name": row["name"],
        "workspace_type": row["workspace_type"],
        "currency": row["default_currency"],
        "role": "owner",
    }
