"""Integration tests for the initial PostgreSQL schema and workspace isolation."""

from __future__ import annotations

import os
from pathlib import Path
from uuid import uuid4

import psycopg
import pytest


MIGRATION = (
    Path(__file__).parents[1] / "migrations" / "0001_core_schema.sql"
)


@pytest.mark.skipif(
    not os.getenv("DATABASE_URL"),
    reason="DATABASE_URL is required for PostgreSQL integration tests",
)
def test_initial_migration_and_workspace_isolation() -> None:
    database_url = os.environ["DATABASE_URL"]
    migration_sql = MIGRATION.read_text(encoding="utf-8")

    with psycopg.connect(database_url, autocommit=True) as conn:
        conn.execute(migration_sql, prepare=False)
        conn.execute("CREATE ROLE paddy_app_test NOLOGIN")
        conn.execute(
            "GRANT USAGE ON SCHEMA public, app_private TO paddy_app_test"
        )
        conn.execute(
            "GRANT SELECT, INSERT, UPDATE, DELETE "
            "ON ALL TABLES IN SCHEMA public TO paddy_app_test"
        )
        conn.execute(
            "GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA app_private "
            "TO paddy_app_test"
        )

        user_a, user_b = uuid4(), uuid4()
        workspace_a, workspace_b = uuid4(), uuid4()
        party_a, party_b = uuid4(), uuid4()

        conn.execute(
            "INSERT INTO users (id, display_name) VALUES (%s, %s), (%s, %s)",
            (user_a, "User A", user_b, "User B"),
        )
        conn.execute(
            """
            INSERT INTO workspaces (id, name, workspace_type, owner_user_id)
            VALUES (%s, 'Workspace A', 'trader', %s),
                   (%s, 'Workspace B', 'farmer', %s)
            """,
            (workspace_a, user_a, workspace_b, user_b),
        )
        conn.execute(
            """
            INSERT INTO workspace_members
                (workspace_id, user_id, role, status, joined_at)
            VALUES (%s, %s, 'owner', 'active', now()),
                   (%s, %s, 'owner', 'active', now())
            """,
            (workspace_a, user_a, workspace_b, user_b),
        )
        conn.execute(
            """
            INSERT INTO parties (id, workspace_id, party_type, display_name)
            VALUES (%s, %s, 'buyer', 'Party A'),
                   (%s, %s, 'farmer', 'Party B')
            """,
            (party_a, workspace_a, party_b, workspace_b),
        )

        # A non-owner, non-BYPASSRLS application role must see only A's rows.
        with conn.transaction():
            conn.execute("SET LOCAL ROLE paddy_app_test")
            conn.execute(
                "SELECT set_config('app.current_user_id', %s, true)",
                (str(user_a),),
            )
            conn.execute(
                "SELECT set_config('app.current_workspace_id', %s, true)",
                (str(workspace_a),),
            )
            visible_users = conn.execute(
                "SELECT id FROM users ORDER BY id"
            ).fetchall()
            assert visible_users == [(user_a,)]

            visible = conn.execute(
                "SELECT display_name FROM parties ORDER BY display_name"
            ).fetchall()
            assert visible == [("Party A",)]

            conn.execute(
                "SELECT set_config('app.current_workspace_id', %s, true)",
                (str(workspace_b),),
            )
            hidden_workspace = conn.execute(
                "SELECT id FROM workspaces"
            ).fetchall()
            assert hidden_workspace == []

            conn.execute(
                "SELECT set_config('app.current_workspace_id', %s, true)",
                (str(workspace_a),),
            )
            with pytest.raises(psycopg.errors.InsufficientPrivilege):
                with conn.transaction():
                    conn.execute(
                        """
                        INSERT INTO parties (workspace_id, party_type, display_name)
                        VALUES (%s, 'buyer', 'Unauthorized')
                        """,
                        (workspace_b,),
                    )

        # Composite foreign keys must reject a cross-workspace relationship.
        with pytest.raises(psycopg.errors.ForeignKeyViolation):
            conn.execute(
                """
                INSERT INTO farms (workspace_id, farmer_party_id, name)
                VALUES (%s, %s, 'Invalid cross-workspace farm')
                """,
                (workspace_a, party_b),
            )
