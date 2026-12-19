"""Runtime database-role safety checks."""

import pytest

from paddy_app import database


class FakeResult:
    def __init__(self, row):
        self.row = row

    def fetchone(self):
        return self.row


class FakeConnection:
    def __init__(self, role):
        self.role = role
        self.closed = False

    def execute(self, query):
        assert "rolsuper" in query
        assert "rolbypassrls" in query
        assert "can_assume_rls_table_owner" in query
        return FakeResult(self.role)

    def close(self):
        self.closed = True


def test_connect_accepts_restricted_non_owner_role(monkeypatch) -> None:
    connection = FakeConnection((False, False, False))
    monkeypatch.setattr(database, "_database_url", lambda: "postgresql://test")
    monkeypatch.setattr(
        database.psycopg, "connect", lambda *args, **kwargs: connection
    )

    assert database._connect() is connection
    assert connection.closed is False


@pytest.mark.parametrize(
    "role",
    [
        (True, False, False),
        (False, True, False),
        (False, False, True),
    ],
)
def test_connect_rejects_privileged_or_table_owner_role(monkeypatch, role) -> None:
    connection = FakeConnection(role)
    monkeypatch.setattr(database, "_database_url", lambda: "postgresql://test")
    monkeypatch.setattr(database.psycopg, "connect", lambda *args, **kwargs: connection)

    with pytest.raises(RuntimeError, match="restricted"):
        database._connect()

    assert connection.closed is True


def test_connect_rejects_missing_role(monkeypatch) -> None:
    connection = FakeConnection(None)
    monkeypatch.setattr(database, "_database_url", lambda: "postgresql://test")
    monkeypatch.setattr(database.psycopg, "connect", lambda *args, **kwargs: connection)

    with pytest.raises(RuntimeError, match="restricted"):
        database._connect()

    assert connection.closed is True
