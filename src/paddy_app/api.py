"""HTTP application entry point and authenticated identity endpoints."""
from __future__ import annotations

from decimal import ROUND_HALF_UP, Decimal
from typing import Annotated, Literal
from uuid import UUID

from fastapi import Depends, FastAPI, Header, HTTPException, Request, Response
from pydantic import BaseModel, Field, field_validator

from paddy_app import __version__, auth
from paddy_app.database import (
    check_database,
    create_google_session,
    create_party,
    create_purchase_draft,
    create_workspace_for_user,
    get_session_user,
    get_workspace_for_user,
    list_user_workspaces,
    revoke_session,
    search_parties,
)

app = FastAPI(
    title="Paddy App API",
    version=__version__,
    description="Backend foundation for Paddy App — Digital Munshi.",
)


class GoogleSignInRequest(BaseModel):
    id_token: str = Field(min_length=1, max_length=8192)


class WorkspaceCreateRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    workspace_type: Literal["trader", "farmer", "mixed"]

    @field_validator("name")
    @classmethod
    def normalize_name(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("Workspace name cannot be blank")
        return cleaned


class PurchaseQuoteLine(BaseModel):
    description: str = Field(min_length=1, max_length=200)
    variety: str | None = Field(default=None, max_length=120)
    quantity: Decimal = Field(gt=0, max_digits=20, decimal_places=6)
    unit_id: UUID
    rate: Decimal = Field(ge=0, max_digits=20, decimal_places=6)
    rate_unit_id: UUID

    @field_validator("description")
    @classmethod
    def normalize_description(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("Line description cannot be blank")
        return cleaned


class PurchaseQuoteRequest(BaseModel):
    lines: list[PurchaseQuoteLine] = Field(min_length=1, max_length=100)


class SessionResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_at: str
    user_id: str


def _bearer_token(authorization: str | None) -> str:
    if not authorization:
        raise HTTPException(status_code=401, detail="Authentication required")
    scheme, separator, token = authorization.partition(" ")
    if not separator or scheme.lower() != "bearer" or not token.strip():
        raise HTTPException(status_code=401, detail="Invalid session")
    return token.strip()


def current_user_id(
    authorization: Annotated[str | None, Header()] = None,
) -> UUID:
    token = _bearer_token(authorization)
    try:
        user_id = get_session_user(token)
    except (ValueError, UnicodeError):
        user_id = None
    if user_id is None:
        raise HTTPException(status_code=401, detail="Invalid or expired session")
    return user_id


@app.post("/trades/purchases/quote", tags=["trading"])
def quote_purchase(
    payload: PurchaseQuoteRequest,
    user_id: Annotated[UUID, Depends(current_user_id)],
) -> dict:
    """Calculate a purchase draft without persisting or confirming it.

    Until workspace conversion lookup is implemented, quantity and rate must
    use the same configured unit. This prevents silent maund/kg/bag conversion.
    """
    calculated_lines = []
    subtotal = Decimal(0)
    for line in payload.lines:
        if line.unit_id != line.rate_unit_id:
            raise HTTPException(
                status_code=422,
                detail="Quantity and rate units must match until a workspace conversion is configured",
            )
        amount = (line.quantity * line.rate).quantize(
            Decimal("0.01"), rounding=ROUND_HALF_UP
        )
        subtotal += amount
        calculated_lines.append({
            "description": line.description,
            "variety": line.variety,
            "quantity": str(line.quantity),
            "unit_id": str(line.unit_id),
            "rate": str(line.rate),
            "rate_unit_id": str(line.rate_unit_id),
            "line_amount": str(amount),
        })
    subtotal = subtotal.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
    return {
        "status": "draft_quote",
        "persisted": False,
        "currency": "PKR",
        "lines": calculated_lines,
        "subtotal": str(subtotal),
        "deductions": "0.00",
        "total_amount": str(subtotal),
        "confirmation_required": True,
    }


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
            status_code=503, detail="Database is not ready"
        ) from exc
    return {"status": "ready", "database": "connected"}


@app.post(
    "/auth/google",
    response_model=SessionResponse,
    tags=["authentication"],
)
def google_sign_in(
    payload: GoogleSignInRequest,
    request: Request,
    response: Response,
) -> SessionResponse:
    """Exchange a verified Google ID token for a revocable app session."""
    try:
        identity = auth.verify_google_id_token(payload.id_token)
        token, user_id, expires_at = create_google_session(
            identity.subject,
            identity.email,
            request.headers.get("user-agent"),
        )
    except auth.InvalidGoogleToken as exc:
        raise HTTPException(
            status_code=401, detail="Invalid Google identity token"
        ) from exc
    except PermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from exc
    except RuntimeError as exc:
        raise HTTPException(
            status_code=503, detail="Authentication is unavailable"
        ) from exc

    response.headers["Cache-Control"] = "no-store"
    response.headers["Pragma"] = "no-cache"
    return SessionResponse(
        access_token=token,
        expires_at=expires_at.isoformat(),
        user_id=str(user_id),
    )


@app.get("/auth/me", tags=["authentication"])
def session_identity(
    user_id: Annotated[UUID, Depends(current_user_id)],
) -> dict[str, str]:
    return {"user_id": str(user_id), "status": "authenticated"}


@app.post("/auth/logout", status_code=204, tags=["authentication"])
def logout(
    user_id: Annotated[UUID, Depends(current_user_id)],
    authorization: Annotated[str | None, Header()] = None,
) -> None:
    revoke_session(_bearer_token(authorization), user_id)


@app.post("/workspaces", status_code=201, tags=["workspaces"])
def create_workspace(
    payload: WorkspaceCreateRequest,
    user_id: Annotated[UUID, Depends(current_user_id)],
) -> dict[str, str]:
    return create_workspace_for_user(
        user_id, payload.name, payload.workspace_type
    )


@app.get("/workspaces", tags=["workspaces"])
def workspaces(
    user_id: Annotated[UUID, Depends(current_user_id)],
) -> dict[str, list[dict[str, str]]]:
    return {"workspaces": list_user_workspaces(user_id)}


@app.get("/workspaces/{workspace_id}", tags=["workspaces"])
def select_workspace(
    workspace_id: UUID,
    user_id: Annotated[UUID, Depends(current_user_id)],
) -> dict[str, str]:
    workspace = get_workspace_for_user(user_id, workspace_id)
    if workspace is None:
        raise HTTPException(status_code=404, detail="Workspace not found")
    return workspace


class PartyCreateRequest(BaseModel):
    party_type: Literal["farmer", "supplier", "buyer", "agent", "customer", "other"]
    display_name: str = Field(min_length=1, max_length=200)
    phone: str | None = Field(default=None, max_length=40)
    address_text: str | None = Field(default=None, max_length=500)
    notes: str | None = Field(default=None, max_length=2000)

    @field_validator("display_name")
    @classmethod
    def normalize_party_name(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("Party name cannot be blank")
        return cleaned


@app.post("/workspaces/{workspace_id}/parties", status_code=201, tags=["parties"])
def add_party(
    workspace_id: UUID,
    payload: PartyCreateRequest,
    user_id: Annotated[UUID, Depends(current_user_id)],
) -> dict:
    return create_party(
        user_id,
        workspace_id,
        payload.party_type,
        payload.display_name,
        payload.phone,
        payload.address_text,
        payload.notes,
    )


@app.get("/workspaces/{workspace_id}/parties", tags=["parties"])
def parties(
    workspace_id: UUID,
    user_id: Annotated[UUID, Depends(current_user_id)],
    query: str = "",
) -> dict[str, list[dict]]:
    return {"parties": search_parties(user_id, workspace_id, query.strip()[:100])}


class PurchaseDraftRequest(BaseModel):
    party_id: UUID
    client_mutation_id: UUID
    lines: list[PurchaseQuoteLine] = Field(min_length=1, max_length=100)
    notes: str | None = Field(default=None, max_length=2000)


@app.post(
    "/workspaces/{workspace_id}/trades/purchases",
    status_code=201,
    tags=["trading"],
)
def save_purchase_draft(
    workspace_id: UUID,
    payload: PurchaseDraftRequest,
    user_id: Annotated[UUID, Depends(current_user_id)],
) -> dict:
    for line in payload.lines:
        if line.unit_id != line.rate_unit_id:
            raise HTTPException(
                status_code=422,
                detail="Quantity and rate units must match until a workspace conversion is configured",
            )
    try:
        return create_purchase_draft(
            user_id,
            workspace_id,
            payload.party_id,
            payload.client_mutation_id,
            [line.model_dump() for line in payload.lines],
            payload.notes,
        )
    except PermissionError as exc:
        raise HTTPException(status_code=404, detail="Workspace not found") from exc
