"""HTTP authentication endpoint tests."""
from __future__ import annotations

from contextlib import AbstractContextManager
from datetime import UTC, datetime
from uuid import uuid4

from fastapi.testclient import TestClient

from paddy_app import api
from paddy_app.auth import GoogleIdentity, InvalidGoogleToken


class FakeResult:
    def __init__(self, row):
        self.row = row

    def fetchone(self):
        return self.row

    def fetchall(self):
        return self.row


class FakeConnection(AbstractContextManager):
    def __init__(self, rows):
        self.rows = list(rows)
        self.calls = []

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc_value, traceback):
        return False

    def execute(self, query, params=None):
        self.calls.append((query, params))
        return FakeResult(self.rows.pop(0))


def test_google_login_issues_opaque_token_and_persists_only_digest(monkeypatch):
    user_id = uuid4()
    connection = FakeConnection(
        [(user_id, "farmer@example.com", True, True), []]
    )
    monkeypatch.setattr(
        api, "verify_google_id_token",
        lambda credential: GoogleIdentity("stable-google-sub", "farmer@example.com"),
    )
    monkeypatch.setattr(api, "connect_database", lambda: connection)

    response = TestClient(api.app).post(
        "/auth/google", json={"credential": "verified-google-id-token"}
    )

    assert response.status_code == 200
    assert response.headers["cache-control"] == "no-store"
    assert response.headers["pragma"] == "no-cache"
    body = response.json()
    assert body["token_type"] == "bearer"
    assert body["user"] == {
        "id": str(user_id),
        "email": "farmer@example.com",
        "is_new": True,
        "needs_workspace_setup": True,
    }
    assert body["workspaces"] == []
    assert len(body["access_token"]) >= 40
    query, params = connection.calls[0]
    assert "auth_login_google" in query
    assert params[0:2] == ("stable-google-sub", "farmer@example.com")
    assert params[2] != body["access_token"]
    assert len(params[2]) == 64
    assert params[3] > datetime.now(UTC)


def test_google_login_rejects_unverified_identity(monkeypatch):
    def reject(_credential):
        raise InvalidGoogleToken("bad token")

    monkeypatch.setattr(api, "verify_google_id_token", reject)
    response = TestClient(api.app).post(
        "/auth/google", json={"credential": "tampered"}
    )
    assert response.status_code == 401


def test_current_user_requires_valid_session(monkeypatch):
    connection = FakeConnection([(uuid4(), "owner@example.com", "active"), []])
    monkeypatch.setattr(api, "connect_database", lambda: connection)
    response = TestClient(api.app).get(
        "/auth/me", headers={"Authorization": "Bearer session-secret"}
    )
    assert response.status_code == 200
    assert response.json()["user"]["status"] == "active"
    assert response.json()["user"]["needs_workspace_setup"] is True
    assert response.json()["workspaces"] == []
    assert connection.calls[0][1][0] != "session-secret"


def test_current_user_rejects_invalid_session(monkeypatch):
    connection = FakeConnection([None, []])
    monkeypatch.setattr(api, "connect_database", lambda: connection)
    response = TestClient(api.app).get(
        "/auth/me", headers={"Authorization": "Bearer invalid-session"}
    )
    assert response.status_code == 401


def test_current_user_rejects_missing_bearer():
    response = TestClient(api.app).get("/auth/me")
    assert response.status_code == 401


def test_workspace_setup_uses_session_digest(monkeypatch):
    workspace_id = uuid4()
    workspace = (workspace_id, "My Farm", "farmer", "owner")
    connection = FakeConnection([(workspace_id,), [workspace]])
    monkeypatch.setattr(api, "connect_database", lambda: connection)
    response = TestClient(api.app).post(
        "/auth/workspace",
        headers={"Authorization": "Bearer session-secret"},
        json={"name": "My Farm", "workspace_type": "farmer"},
    )
    assert response.status_code == 200
    assert response.json() == {
        "workspace_id": str(workspace_id),
        "status": "created",
        "workspaces": [
            {
                "id": str(workspace_id),
                "name": "My Farm",
                "workspace_type": "farmer",
                "role": "owner",
            }
        ],
    }
    assert connection.calls[0][1][1:] == ("My Farm", "farmer")
    assert connection.calls[0][1][0] != "session-secret"


def test_logout_revokes_only_current_session(monkeypatch):
    connection = FakeConnection([(True,)])
    monkeypatch.setattr(api, "connect_database", lambda: connection)
    response = TestClient(api.app).post(
        "/auth/logout", headers={"Authorization": "Bearer session-secret"}
    )
    assert response.status_code == 204
    assert connection.calls[0][1][0] != "session-secret"
