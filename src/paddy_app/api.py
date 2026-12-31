"""HTTP application entry point for Paddy App."""
from __future__ import annotations

import hashlib
import secrets
from datetime import UTC, datetime, timedelta
from typing import Literal

import psycopg
from fastapi import FastAPI, Header, HTTPException, Response
from pydantic import BaseModel, Field

from paddy_app import __version__
from paddy_app.auth import InvalidGoogleToken, verify_google_id_token
from paddy_app.database import check_database, connect_database
from paddy_app.munshi_ai import DraftAIUnavailable
from paddy_app.munshi_ai import converse as ai_converse

SESSION_LIFETIME = timedelta(days=30)

app = FastAPI(
    title="Paddy App API",
    version=__version__,
    description="Backend foundation for Paddy App — Digital Munshi.",
)


class GoogleLoginRequest(BaseModel):
    credential: str = Field(min_length=1, max_length=16384)


class WorkspaceSetupRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    workspace_type: Literal["farmer", "trader", "mixed"]


class DraftMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=2000)


class EntryDraftRequest(BaseModel):
    entry_type: Literal["purchase", "sale"]
    workspace_id: str = Field(min_length=1, max_length=64)
    messages: list[DraftMessage] = Field(min_length=1, max_length=16)


def _bearer_token(authorization: str | None) -> str:
    if not authorization:
        raise HTTPException(status_code=401, detail="Authentication required")
    scheme, separator, token = authorization.partition(" ")
    if not separator or scheme.lower() != "bearer" or not token.strip():
        raise HTTPException(status_code=401, detail="Invalid session")
    return token.strip()


def _token_digest(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def _auth_database_error(exc: psycopg.Error) -> HTTPException:
    if exc.sqlstate == "28000":
        return HTTPException(status_code=401, detail="Session or account is not active")
    if exc.sqlstate == "23505":
        return HTTPException(
            status_code=409, detail="Workspace setup is already complete"
        )
    if exc.sqlstate == "22023":
        return HTTPException(
            status_code=422, detail="Invalid authentication or workspace details"
        )
    return HTTPException(status_code=503, detail="Authentication service unavailable")


@app.get("/healthz", tags=["operations"])
def health() -> dict[str, str]:
    """Process liveness only; does not imply database readiness."""
    return {"status": "ok", "service": "paddy-app-api", "version": __version__}


@app.get("/readyz", tags=["operations"])
def readiness() -> dict[str, str]:
    """Report ready only when the configured PostgreSQL database responds."""
    try:
        check_database()
    except Exception as exc:
        raise HTTPException(
            status_code=503,
            detail="Database is not ready",
        ) from exc
    return {"status": "ready", "database": "connected"}


@app.post("/auth/google", tags=["authentication"])
def google_login(
    payload: GoogleLoginRequest, response: Response
) -> dict[str, object]:
    """Verify Google, provision/reuse its stable identity, and issue a session."""
    try:
        identity = verify_google_id_token(payload.credential)
    except InvalidGoogleToken as exc:
        raise HTTPException(
            status_code=401, detail="Google sign-in was not verified"
        ) from exc
    except RuntimeError as exc:
        raise HTTPException(
            status_code=503, detail="Google sign-in is not configured"
        ) from exc

    raw_session = secrets.token_urlsafe(32)
    expires_at = datetime.now(UTC) + SESSION_LIFETIME
    try:
        with connect_database() as conn:
            row = conn.execute(
                """
                SELECT user_id, email, is_new, needs_workspace_setup
                FROM app_private.auth_login_google(%s, %s, %s, %s)
                """,
                (
                    identity.subject,
                    identity.email,
                    _token_digest(raw_session),
                    expires_at,
                ),
            ).fetchone()
            workspace_rows = conn.execute(
                """
                SELECT workspace_id, name, workspace_type, role
                FROM app_private.auth_list_workspaces(%s)
                """,
                (_token_digest(raw_session),),
            ).fetchall()
    except psycopg.Error as exc:
        raise _auth_database_error(exc) from exc
    except RuntimeError as exc:
        raise HTTPException(
            status_code=503, detail="Authentication service unavailable"
        ) from exc

    response.headers["Cache-Control"] = "no-store"
    response.headers["Pragma"] = "no-cache"
    return {
        "access_token": raw_session,
        "token_type": "bearer",
        "expires_at": expires_at.isoformat(),
        "user": {
            "id": str(row[0]),
            "email": row[1],
            "is_new": row[2],
            "needs_workspace_setup": row[3],
        },
        "workspaces": [
            {
                "id": str(item[0]),
                "name": item[1],
                "workspace_type": item[2],
                "role": item[3],
            }
            for item in workspace_rows
        ],
    }


@app.get("/auth/me", tags=["authentication"])
def current_user(authorization: str | None = Header(default=None)) -> dict[str, object]:
    """Resolve the current user only from a valid, non-revoked bearer session."""
    token = _bearer_token(authorization)
    try:
        with connect_database() as conn:
            row = conn.execute(
                "SELECT user_id, email, status "
                "FROM app_private.auth_session_user(%s)",
                (_token_digest(token),),
            ).fetchone()
            workspace_rows = conn.execute(
                """
                SELECT workspace_id, name, workspace_type, role
                FROM app_private.auth_list_workspaces(%s)
                """,
                (_token_digest(token),),
            ).fetchall()
    except (psycopg.Error, RuntimeError) as exc:
        raise HTTPException(
            status_code=503, detail="Authentication service unavailable"
        ) from exc
    if row is None:
        raise HTTPException(status_code=401, detail="Session is invalid or expired")
    return {
        "user": {
            "id": str(row[0]),
            "email": row[1],
            "status": row[2],
            "needs_workspace_setup": not workspace_rows,
        },
        "workspaces": [
            {
                "id": str(item[0]),
                "name": item[1],
                "workspace_type": item[2],
                "role": item[3],
            }
            for item in workspace_rows
        ],
    }


@app.post("/auth/workspace", tags=["authentication"])
def create_workspace(
    payload: WorkspaceSetupRequest,
    authorization: str | None = Header(default=None),
) -> dict[str, object]:
    """Create the first workspace for the authenticated account."""
    token = _bearer_token(authorization)
    try:
        with connect_database() as conn:
            workspace_id = conn.execute(
                "SELECT app_private.auth_create_workspace(%s, %s, %s)",
                (_token_digest(token), payload.name, payload.workspace_type),
            ).fetchone()[0]
            workspace_rows = conn.execute(
                """
                SELECT workspace_id, name, workspace_type, role
                FROM app_private.auth_list_workspaces(%s)
                """,
                (_token_digest(token),),
            ).fetchall()
    except psycopg.Error as exc:
        raise _auth_database_error(exc) from exc
    except RuntimeError as exc:
        raise HTTPException(
            status_code=503, detail="Authentication service unavailable"
        ) from exc
    return {
        "workspace_id": str(workspace_id),
        "status": "created",
        "workspaces": [
            {
                "id": str(item[0]),
                "name": item[1],
                "workspace_type": item[2],
                "role": item[3],
            }
            for item in workspace_rows
        ],
    }


@app.post("/auth/logout", status_code=204, tags=["authentication"])
def logout(authorization: str | None = Header(default=None)) -> None:
    """Revoke the current session; other devices remain signed in."""
    token = _bearer_token(authorization)
    try:
        with connect_database() as conn:
            conn.execute(
                "SELECT app_private.auth_logout(%s)", (_token_digest(token),)
            )
    except (psycopg.Error, RuntimeError) as exc:
        raise HTTPException(
            status_code=503, detail="Authentication service unavailable"
        ) from exc



@app.post("/munshi/entry-draft", tags=["munshi"])
def munshi_entry_draft(
    payload: EntryDraftRequest,
    authorization: str | None = Header(default=None),
) -> dict[str, object]:
    """Continue an AI-assisted draft; this endpoint never writes financial records."""
    token = _bearer_token(authorization)
    digest = _token_digest(token)
    try:
        with connect_database() as conn:
            user = conn.execute(
                "SELECT user_id FROM app_private.auth_session_user(%s)",
                (digest,),
            ).fetchone()
            memberships = conn.execute(
                """
                SELECT workspace_id
                FROM app_private.auth_list_workspaces(%s)
                """,
                (digest,),
            ).fetchall()
    except (psycopg.Error, RuntimeError) as exc:
        raise HTTPException(
            status_code=503, detail="Authentication service unavailable"
        ) from exc
    if user is None:
        raise HTTPException(status_code=401, detail="Session is invalid or expired")
    if not any(str(row[0]) == payload.workspace_id for row in memberships):
        raise HTTPException(status_code=403, detail="Workspace access denied")

    conversation = [
        {"role": message.role, "content": message.content}
        for message in payload.messages
    ]
    if conversation[-1]["role"] != "user":
        raise HTTPException(status_code=422, detail="Last message must be from user")
    try:
        return ai_converse(payload.entry_type, conversation)
    except DraftAIUnavailable as exc:
        raise HTTPException(
            status_code=503,
            detail="Munshi AI abhi configured ya available nahi hai.",
        ) from exc
