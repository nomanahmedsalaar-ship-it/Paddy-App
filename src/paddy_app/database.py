"""Small, fail-closed PostgreSQL connectivity helpers.

The API runtime must use a restricted, non-owner database role. Secrets must
never be committed to the repository.
"""
from __future__ import annotations

import os

import psycopg


def connect_database() -> psycopg.Connection:
    """Open a connection and reject roles that can bypass business-data RLS."""
    database_url = os.environ.get("DATABASE_URL")
    if not database_url:
        raise RuntimeError("DATABASE_URL is not configured")

    connection = psycopg.connect(database_url, connect_timeout=5)
    try:
        role = connection.execute(
            """
            SELECT r.rolsuper, r.rolbypassrls,
                EXISTS (
                    SELECT 1
                    FROM pg_class AS c
                    JOIN pg_namespace AS n ON n.oid = c.relnamespace
                    WHERE c.relrowsecurity
                      AND n.nspname NOT IN ('pg_catalog', 'information_schema')
                      AND (
                          c.relowner = r.oid
                          OR pg_has_role(r.oid, c.relowner, 'MEMBER')
                      )
                ) AS owns_rls_tables
            FROM pg_roles AS r
            WHERE r.rolname = current_user
            """
        ).fetchone()
        if role is None:
            raise RuntimeError("Unable to verify PostgreSQL runtime role")
        if any(role):
            raise RuntimeError(
                "Unsafe PostgreSQL runtime role: use a non-superuser, "
                "non-BYPASSRLS role that does not own RLS-protected tables"
            )
        return connection
    except Exception:
        connection.close()
        raise


def check_database() -> None:
    """Raise when DATABASE_URL is missing or PostgreSQL cannot be reached."""
    with connect_database() as connection:
        connection.execute("SELECT 1").fetchone()
