"""Unit tests for PostgreSQL runtime-role enforcement."""
from __future__ import annotations

from unittest.mock import Mock

import pytest

from paddy_app import database


@pytest.mark.parametrize(
    "role",
    [
        (False, False, False),
        (False, False, None),
    ],
)
def test_connect_database_accepts_restricted_role(monkeypatch, role):
    connection = Mock()
    connection.execute.return_value.fetchone.return_value = role
    monkeypatch.setenv("DATABASE_URL", "postgresql://example.invalid/paddy")
    monkeypatch.setattr(database.psycopg, "connect", lambda *args, **kwargs: connection)

    assert database.connect_database() is connection
    connection.close.assert_not_called()


@pytest.mark.parametrize(
    "role",
    [
        (True, False, False),
        (False, True, False),
        (False, False, True),
    ],
)
def test_connect_database_rejects_privileged_role_and_closes(
    monkeypatch, role
):
    connection = Mock()
    connection.execute.return_value.fetchone.return_value = role
    monkeypatch.setenv("DATABASE_URL", "postgresql://example.invalid/paddy")
    monkeypatch.setattr(database.psycopg, "connect", lambda *args, **kwargs: connection)

    with pytest.raises(RuntimeError, match="Unsafe PostgreSQL runtime role"):
        database.connect_database()

    connection.close.assert_called_once()


def test_connect_database_fails_when_role_cannot_be_verified(monkeypatch):
    connection = Mock()
    connection.execute.return_value.fetchone.return_value = None
    monkeypatch.setenv("DATABASE_URL", "postgresql://example.invalid/paddy")
    monkeypatch.setattr(database.psycopg, "connect", lambda *args, **kwargs: connection)

    with pytest.raises(RuntimeError, match="Unable to verify PostgreSQL runtime role"):
        database.connect_database()

    connection.close.assert_called_once()


def test_connect_database_requires_url(monkeypatch):
    monkeypatch.delenv("DATABASE_URL", raising=False)

    with pytest.raises(RuntimeError, match="DATABASE_URL is not configured"):
        database.connect_database()
