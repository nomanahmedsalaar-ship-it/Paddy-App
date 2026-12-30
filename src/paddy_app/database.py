"""Small, fail-closed PostgreSQL connectivity helpers.

No connection is opened at import time. The API obtains its database URL from
the process environment; secrets must never be committed to the repository.
"""
from __future__ import annotations

import os

import psycopg


def connect_database() -> psycopg.Connection:
    """Open a short-lived connection using the private backend DB credential."""
    database_url = os.environ.get("DATABASE_URL")
    if not database_url:
        raise RuntimeError("DATABASE_URL is not configured")
    return psycopg.connect(database_url, connect_timeout=5)


def check_database() -> None:
    """Raise when DATABASE_URL is missing or PostgreSQL cannot be reached."""
    with connect_database() as connection:
        connection.execute("SELECT 1").fetchone()
