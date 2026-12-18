"""Tests for Google sign-in, bearer sessions, and workspace authorization."""
from datetime import UTC, datetime, timedelta
from decimal import Decimal
from uuid import uuid4

from fastapi.testclient import TestClient

from paddy_app import api, auth

client = TestClient(api.app)


def test_google_sign_in_exchanges_verified_identity_for_session(monkeypatch) -> None:
    user_id = uuid4()
    expires = datetime.now(UTC) + timedelta(days=30)
    monkeypatch.setattr(
        api.auth,
        "verify_google_id_token",
        lambda token: auth.GoogleIdentity("stable-google-sub", "user@example.com"),
    )
    calls = {}

    def create_session(subject, email, user_agent):
        calls.update(subject=subject, email=email, user_agent=user_agent)
        return "opaque-session-token", user_id, expires

    monkeypatch.setattr(api, "create_google_session", create_session)
    response = client.post(
        "/auth/google",
        json={"id_token": "signed-google-token"},
        headers={"user-agent": "Paddy Android"},
    )

    assert response.status_code == 200
    assert response.json()["access_token"] == "opaque-session-token"
    assert response.json()["token_type"] == "bearer"
    assert response.json()["user_id"] == str(user_id)
    assert response.headers["cache-control"] == "no-store"
    assert response.headers["pragma"] == "no-cache"
    assert calls == {
        "subject": "stable-google-sub",
        "email": "user@example.com",
        "user_agent": "Paddy Android",
    }


def test_google_sign_in_rejects_invalid_google_token(monkeypatch) -> None:
    def reject(token):
        raise auth.InvalidGoogleToken("private verifier details")

    monkeypatch.setattr(api.auth, "verify_google_id_token", reject)
    response = client.post("/auth/google", json={"id_token": "bad-token"})

    assert response.status_code == 401
    assert response.json() == {"detail": "Invalid Google identity token"}
    assert "private verifier details" not in response.text


def test_google_sign_in_rejects_missing_token() -> None:
    response = client.post("/auth/google", json={})
    assert response.status_code == 422


def test_me_requires_valid_bearer_session(monkeypatch) -> None:
    user_id = uuid4()
    monkeypatch.setattr(api, "get_session_user", lambda token: user_id)

    response = client.get("/auth/me", headers={"Authorization": "Bearer session-123"})

    assert response.status_code == 200
    assert response.json() == {"user_id": str(user_id), "status": "authenticated"}


def test_me_rejects_missing_or_expired_session(monkeypatch) -> None:
    monkeypatch.setattr(api, "get_session_user", lambda token: None)

    missing = client.get("/auth/me")
    expired = client.get("/auth/me", headers={"Authorization": "Bearer expired-token"})

    assert missing.status_code == 401
    assert expired.status_code == 401


def test_logout_revokes_current_session(monkeypatch) -> None:
    user_id = uuid4()
    calls = []
    monkeypatch.setattr(api, "get_session_user", lambda token: user_id)
    monkeypatch.setattr(api, "revoke_session", lambda token, uid: calls.append((token, uid)))

    response = client.post("/auth/logout", headers={"Authorization": "Bearer active-token"})

    assert response.status_code == 204
    assert calls == [("active-token", user_id)]


def test_workspaces_lists_only_active_memberships(monkeypatch) -> None:
    user_id = uuid4()
    workspace_id = uuid4()
    monkeypatch.setattr(api, "get_session_user", lambda token: user_id)
    monkeypatch.setattr(
        api,
        "list_user_workspaces",
        lambda uid: [{"workspace_id": str(workspace_id), "role": "owner"}],
    )

    response = client.get("/workspaces", headers={"Authorization": "Bearer valid-token"})

    assert response.status_code == 200
    assert response.json() == {
        "workspaces": [{"workspace_id": str(workspace_id), "role": "owner"}]
    }


def test_workspace_selection_hides_non_member_workspace(monkeypatch) -> None:
    user_id = uuid4()
    workspace_id = uuid4()
    monkeypatch.setattr(api, "get_session_user", lambda token: user_id)
    monkeypatch.setattr(api, "get_workspace_for_user", lambda uid, wid: None)

    response = client.get(
        f"/workspaces/{workspace_id}",
        headers={"Authorization": "Bearer valid-token"},
    )

    assert response.status_code == 404
    assert response.json() == {"detail": "Workspace not found"}


def test_workspace_selection_returns_authorized_workspace(monkeypatch) -> None:
    user_id = uuid4()
    workspace_id = uuid4()
    workspace = {
        "workspace_id": str(workspace_id),
        "name": "Demo Trader",
        "workspace_type": "trader",
        "currency": "PKR",
        "role": "owner",
    }
    monkeypatch.setattr(api, "get_session_user", lambda token: user_id)
    monkeypatch.setattr(api, "get_workspace_for_user", lambda uid, wid: workspace)

    response = client.get(
        f"/workspaces/{workspace_id}",
        headers={"Authorization": "Bearer valid-token"},
    )

    assert response.status_code == 200
    assert response.json() == workspace



def test_workspace_creation_requires_session(monkeypatch) -> None:
    monkeypatch.setattr(api, "get_session_user", lambda token: None)
    response = client.post(
        "/workspaces",
        json={"name": "My Paddy Business", "workspace_type": "trader"},
    )
    assert response.status_code == 401


def test_workspace_creation_creates_owner_membership(monkeypatch) -> None:
    user_id = uuid4()
    expected = {
        "workspace_id": str(uuid4()),
        "name": "My Paddy Business",
        "workspace_type": "trader",
        "currency": "PKR",
        "role": "owner",
    }
    calls = []
    monkeypatch.setattr(api, "get_session_user", lambda token: user_id)

    def create_workspace(uid, name, workspace_type):
        calls.append((uid, name, workspace_type))
        return expected

    monkeypatch.setattr(api, "create_workspace_for_user", create_workspace)
    response = client.post(
        "/workspaces",
        json={"name": "  My Paddy Business  ", "workspace_type": "trader"},
        headers={"Authorization": "Bearer valid-token"},
    )

    assert response.status_code == 201
    assert response.json() == expected
    assert calls == [(user_id, "My Paddy Business", "trader")]


def test_workspace_creation_rejects_blank_name(monkeypatch) -> None:
    monkeypatch.setattr(api, "get_session_user", lambda token: uuid4())
    response = client.post(
        "/workspaces",
        json={"name": "   ", "workspace_type": "farmer"},
        headers={"Authorization": "Bearer valid-token"},
    )
    assert response.status_code == 422


def test_workspace_creation_rejects_unknown_type(monkeypatch) -> None:
    monkeypatch.setattr(api, "get_session_user", lambda token: uuid4())
    response = client.post(
        "/workspaces",
        json={"name": "Business", "workspace_type": "fuel_station"},
        headers={"Authorization": "Bearer valid-token"},
    )
    assert response.status_code == 422


def test_purchase_quote_calculates_decimal_total_without_persisting(monkeypatch) -> None:
    user_id = uuid4()
    unit_id = uuid4()
    monkeypatch.setattr(api, "get_session_user", lambda token: user_id)
    response = client.post(
        "/trades/purchases/quote",
        headers={"Authorization": "Bearer valid-token"},
        json={
            "lines": [
                {
                    "description": "Super Basmati paddy",
                    "variety": "Super Basmati",
                    "quantity": "12.500",
                    "unit_id": str(unit_id),
                    "rate": "2500.00",
                    "rate_unit_id": str(unit_id),
                },
                {
                    "description": "IRRI paddy",
                    "quantity": "2",
                    "unit_id": str(unit_id),
                    "rate": "1800",
                    "rate_unit_id": str(unit_id),
                },
            ]
        },
    )

    assert response.status_code == 200
    data = response.json()
    assert data["persisted"] is False
    assert data["subtotal"] == "34850.00"
    assert data["total_amount"] == "34850.00"
    assert data["confirmation_required"] is True
    assert data["lines"][0]["line_amount"] == "31250.00"


def test_purchase_quote_requires_authentication() -> None:
    response = client.post(
        "/trades/purchases/quote",
        json={"lines": []},
    )
    assert response.status_code == 401


def test_purchase_quote_rejects_implicit_unit_conversion(monkeypatch) -> None:
    monkeypatch.setattr(api, "get_session_user", lambda token: uuid4())
    response = client.post(
        "/trades/purchases/quote",
        headers={"Authorization": "Bearer valid-token"},
        json={
            "lines": [{
                "description": "Paddy",
                "quantity": "10",
                "unit_id": str(uuid4()),
                "rate": "2500",
                "rate_unit_id": str(uuid4()),
            }]
        },
    )

    assert response.status_code == 422
    assert "units must match" in response.json()["detail"]



def test_party_creation_requires_authentication() -> None:
    response = client.post(
        f"/workspaces/{uuid4()}/parties",
        json={"party_type": "farmer", "display_name": "Ali"},
    )
    assert response.status_code == 401


def test_party_creation_normalizes_name_and_scopes_workspace(monkeypatch) -> None:
    user_id = uuid4()
    workspace_id = uuid4()
    party_id = uuid4()
    calls = []
    expected = {
        "id": str(party_id),
        "party_type": "farmer",
        "display_name": "Ali Ahmed",
        "phone": "03001234567",
        "address_text": None,
        "notes": None,
    }
    monkeypatch.setattr(api, "get_session_user", lambda token: user_id)

    def create(uid, wid, party_type, name, phone, address, notes):
        calls.append((uid, wid, party_type, name, phone, address, notes))
        return expected

    monkeypatch.setattr(api, "create_party", create)
    response = client.post(
        f"/workspaces/{workspace_id}/parties",
        headers={"Authorization": "Bearer valid-token"},
        json={
            "party_type": "farmer",
            "display_name": "  Ali Ahmed  ",
            "phone": "03001234567",
        },
    )

    assert response.status_code == 201
    assert response.json() == expected
    assert calls == [(user_id, workspace_id, "farmer", "Ali Ahmed", "03001234567", None, None)]


def test_party_search_is_authenticated_and_workspace_scoped(monkeypatch) -> None:
    user_id = uuid4()
    workspace_id = uuid4()
    calls = []
    monkeypatch.setattr(api, "get_session_user", lambda token: user_id)
    monkeypatch.setattr(
        api,
        "search_parties",
        lambda uid, wid, query: calls.append((uid, wid, query)) or [],
    )

    response = client.get(
        f"/workspaces/{workspace_id}/parties?query=  Ali  ",
        headers={"Authorization": "Bearer valid-token"},
    )

    assert response.status_code == 200
    assert response.json() == {"parties": []}
    assert calls == [(user_id, workspace_id, "Ali")]


def test_party_creation_rejects_blank_name(monkeypatch) -> None:
    monkeypatch.setattr(api, "get_session_user", lambda token: uuid4())
    response = client.post(
        f"/workspaces/{uuid4()}/parties",
        headers={"Authorization": "Bearer valid-token"},
        json={"party_type": "buyer", "display_name": "   "},
    )
    assert response.status_code == 422


def test_purchase_draft_requires_authentication() -> None:
    response = client.post(
        f"/workspaces/{uuid4()}/trades/purchases",
        json={
            "party_id": str(uuid4()),
            "client_mutation_id": str(uuid4()),
            "lines": [{
                "description": "Paddy",
                "quantity": "5",
                "unit_id": str(uuid4()),
                "rate": "2500",
                "rate_unit_id": str(uuid4()),
            }],
        },
    )
    assert response.status_code == 401


def test_purchase_draft_persists_with_idempotency_key(monkeypatch) -> None:
    user_id = uuid4()
    workspace_id = uuid4()
    party_id = uuid4()
    mutation_id = uuid4()
    unit_id = uuid4()
    calls = []
    monkeypatch.setattr(api, "get_session_user", lambda token: user_id)

    def save(uid, wid, pid, mutation, lines, notes):
        calls.append((uid, wid, pid, mutation, lines, notes))
        return {
            "purchase_id": str(uuid4()),
            "document_number": "PUR-123456789ABC",
            "currency": "PKR",
            "subtotal": "12500.00",
            "total_amount": "12500.00",
            "status": "draft",
            "replayed": False,
        }

    monkeypatch.setattr(api, "create_purchase_draft", save)
    response = client.post(
        f"/workspaces/{workspace_id}/trades/purchases",
        headers={"Authorization": "Bearer valid-token"},
        json={
            "party_id": str(party_id),
            "client_mutation_id": str(mutation_id),
            "lines": [{
                "description": "IRRI-6",
                "variety": "IRRI-6",
                "quantity": "5",
                "unit_id": str(unit_id),
                "rate": "2500",
                "rate_unit_id": str(unit_id),
            }],
        },
    )

    assert response.status_code == 201
    assert response.json()["status"] == "draft"
    assert response.json()["currency"] == "PKR"
    assert calls[0][0:4] == (user_id, workspace_id, party_id, mutation_id)
    assert calls[0][4][0]["quantity"] == Decimal("5")


def test_purchase_draft_rejects_implicit_unit_conversion(monkeypatch) -> None:
    monkeypatch.setattr(api, "get_session_user", lambda token: uuid4())
    response = client.post(
        f"/workspaces/{uuid4()}/trades/purchases",
        headers={"Authorization": "Bearer valid-token"},
        json={
            "party_id": str(uuid4()),
            "client_mutation_id": str(uuid4()),
            "lines": [{
                "description": "Paddy",
                "quantity": "5",
                "unit_id": str(uuid4()),
                "rate": "2500",
                "rate_unit_id": str(uuid4()),
            }],
        },
    )
    assert response.status_code == 422
