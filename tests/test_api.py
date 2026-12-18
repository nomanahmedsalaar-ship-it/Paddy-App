"""Tests for the API liveness and database readiness contract."""

from fastapi.testclient import TestClient

from paddy_app import api


client = TestClient(api.app)


def test_health_does_not_require_database() -> None:
    response = client.get("/healthz")

    assert response.status_code == 200
    assert response.json()["status"] == "ok"
    assert response.json()["service"] == "paddy-app-api"


def test_readiness_returns_503_when_database_is_unavailable(monkeypatch) -> None:
    def unavailable() -> None:
        raise RuntimeError("private connection detail")

    monkeypatch.setattr(api, "check_database", unavailable)
    response = client.get("/readyz")

    assert response.status_code == 503
    assert response.json() == {"detail": "Database is not ready"}
    assert "private connection detail" not in response.text


def test_readiness_returns_ready_when_database_responds(monkeypatch) -> None:
    monkeypatch.setattr(api, "check_database", lambda: None)
    response = client.get("/readyz")

    assert response.status_code == 200
    assert response.json() == {"status": "ready", "database": "connected"}
