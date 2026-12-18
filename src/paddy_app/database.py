"""PostgreSQL access helpers for identity, sessions, and workspace context."""
from __future__ import annotations

import hashlib
import os
import secrets
import uuid
from datetime import UTC, datetime, timedelta
from decimal import ROUND_HALF_UP, Decimal

import psycopg
from psycopg.rows import dict_row


def _database_url() -> str:
    value = os.environ.get("DATABASE_URL")
    if not value:
        raise RuntimeError("DATABASE_URL is not configured")
    return value


def check_database() -> None:
    with psycopg.connect(_database_url(), connect_timeout=3) as connection:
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
        psycopg.connect(_database_url(), row_factory=dict_row) as connection,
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
        psycopg.connect(_database_url(), row_factory=dict_row) as connection,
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
    with psycopg.connect(_database_url()) as connection, connection.transaction():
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
        psycopg.connect(_database_url(), row_factory=dict_row) as connection,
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
        psycopg.connect(_database_url(), row_factory=dict_row) as connection,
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
        psycopg.connect(_database_url(), row_factory=dict_row) as connection,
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


def create_party(
    user_id: uuid.UUID,
    workspace_id: uuid.UUID,
    party_type: str,
    display_name: str,
    phone: str | None = None,
    address_text: str | None = None,
    notes: str | None = None,
) -> dict[str, str | None]:
    """Create a party inside a workspace the caller actively belongs to."""
    party_id = uuid.uuid4()
    with (
        psycopg.connect(_database_url(), row_factory=dict_row) as connection,
        connection.transaction(),
    ):
        _set_user_context(connection, user_id)
        connection.execute(
            "SELECT set_config('app.current_workspace_id', %s, true)",
            (str(workspace_id),),
        )
        row = connection.execute(
            """
            INSERT INTO parties
                (id, workspace_id, party_type, display_name, phone, address_text, notes)
            VALUES (%s, %s, %s, %s, %s, %s, %s)
            RETURNING id, party_type, display_name, phone, address_text, notes
            """,
            (party_id, workspace_id, party_type, display_name, phone, address_text, notes),
        ).fetchone()
    return {key: str(value) if key == "id" else value for key, value in row.items()}


def search_parties(
    user_id: uuid.UUID, workspace_id: uuid.UUID, query: str
) -> list[dict[str, str | None]]:
    """Search only active, non-deleted parties in the caller's workspace."""
    with (
        psycopg.connect(_database_url(), row_factory=dict_row) as connection,
        connection.transaction(),
    ):
        _set_user_context(connection, user_id)
        connection.execute(
            "SELECT set_config('app.current_workspace_id', %s, true)",
            (str(workspace_id),),
        )
        rows = connection.execute(
            """
            SELECT id, party_type, display_name, phone, address_text, notes
            FROM parties
            WHERE workspace_id = %s AND deleted_at IS NULL
              AND (%s = '' OR display_name ILIKE %s OR phone ILIKE %s)
            ORDER BY display_name
            LIMIT 50
            """,
            (workspace_id, query, f"%{query}%", f"%{query}%"),
        ).fetchall()
    return [
        {key: str(value) if key == "id" else value for key, value in row.items()}
        for row in rows
    ]



def create_purchase_draft(
    user_id: uuid.UUID,
    workspace_id: uuid.UUID,
    party_id: uuid.UUID,
    client_mutation_id: uuid.UUID,
    lines: list[dict[str, object]],
    notes: str | None = None,
) -> dict[str, object]:
    """Persist an idempotent purchase draft within an active workspace."""
    document_id = uuid.uuid4()
    document_number = f"PUR-{document_id.hex[:12].upper()}"
    subtotal = sum(
        (Decimal(str(line["quantity"])) * Decimal(str(line["rate"]))).quantize(
            Decimal("0.01"), rounding=ROUND_HALF_UP
        )
        for line in lines
    )
    with (
        psycopg.connect(_database_url(), row_factory=dict_row) as connection,
        connection.transaction(),
    ):
        _set_user_context(connection, user_id)
        connection.execute(
            "SELECT set_config('app.current_workspace_id', %s, true)",
            (str(workspace_id),),
        )
        existing = connection.execute(
            """
            SELECT id, document_number, subtotal, total_amount, status
            FROM trade_documents
            WHERE workspace_id = %s AND client_mutation_id = %s
            """,
            (workspace_id, client_mutation_id),
        ).fetchone()
        if existing:
            return {
                "purchase_id": str(existing["id"]),
                "document_number": existing["document_number"],
                "subtotal": str(existing["subtotal"]),
                "total_amount": str(existing["total_amount"]),
                "status": existing["status"],
                "replayed": True,
            }
        document = connection.execute(
            """
            INSERT INTO trade_documents
                (id, workspace_id, document_type, document_number, party_id,
                 currency, subtotal, deductions, total_amount, status,
                 notes, created_by, client_mutation_id)
            SELECT %s, %s, 'purchase', %s, %s, w.default_currency,
                   %s, 0, %s, 'draft', %s, %s, %s
            FROM workspaces w
            WHERE w.id = %s
            RETURNING id, document_number, currency, subtotal, total_amount, status
            """,
            (
                document_id, workspace_id, document_number, party_id,
                subtotal, subtotal, notes, user_id, client_mutation_id, workspace_id,
            ),
        ).fetchone()
        if document is None:
            raise PermissionError("Workspace not found or access denied")
        for index, line in enumerate(lines, start=1):
            amount = (
                Decimal(str(line["quantity"])) * Decimal(str(line["rate"]))
            ).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
            connection.execute(
                """
                INSERT INTO trade_document_lines
                    (workspace_id, document_id, line_number, item_description,
                     variety, quantity, unit_id, rate, rate_unit_id, line_amount)
                VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
                """,
                (
                    workspace_id, document_id, index, line["description"],
                    line.get("variety"), line["quantity"], line["unit_id"],
                    line["rate"], line["rate_unit_id"], amount,
                ),
            )
    return {
        "purchase_id": str(document["id"]),
        "document_number": document["document_number"],
        "currency": document["currency"],
        "subtotal": str(document["subtotal"]),
        "total_amount": str(document["total_amount"]),
        "status": document["status"],
        "replayed": False,
    }
