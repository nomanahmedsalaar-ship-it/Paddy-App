"""Integration tests for the initial PostgreSQL schema and workspace isolation."""

# ruff: noqa: I001

import os
import threading
from pathlib import Path
from uuid import uuid4

import psycopg
import pytest

from paddy_app.financial import (
    AllocationPermissionDenied,
    IdempotencyConflict,
    record_payment_allocation_event,
)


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
    trader_migration = (
        MIGRATION.parent / "0002_trader_ledger.sql"
    ).read_text(encoding="utf-8")
    stock_migration = (
        MIGRATION.parent / "0003_stock_movements.sql"
    ).read_text(encoding="utf-8")
    audit_sync_migration = (
        MIGRATION.parent / "0004_audit_and_sync.sql"
    ).read_text(encoding="utf-8")
    sync_integrity_migration = (
        MIGRATION.parent / "0005_sync_integrity.sql"
    ).read_text(encoding="utf-8")
    function_search_path_migration = (
        MIGRATION.parent / "0006_function_search_path.sql"
    ).read_text(encoding="utf-8")
    financial_immutability_migration = (
        MIGRATION.parent / "0007_financial_immutability.sql"
    ).read_text(encoding="utf-8")
    payment_allocation_concurrency_migration = (
        MIGRATION.parent / "0008_payment_allocation_concurrency.sql"
    ).read_text(encoding="utf-8")
    financial_correction_migration = (
        MIGRATION.parent / "0009_financial_correction_events.sql"
    ).read_text(encoding="utf-8")
    journal_reversal_migration = (
        MIGRATION.parent / "0010_journal_reversal_validation.sql"
    ).read_text(encoding="utf-8")
    auth_sessions_migration = (
        MIGRATION.parent / "0011_auth_sessions.sql"
    ).read_text(encoding="utf-8")
    google_auth_migration = (
        MIGRATION.parent / "0012_google_auth_functions.sql"
    ).read_text(encoding="utf-8")
    workspace_list_migration = (
        MIGRATION.parent / "0013_auth_list_workspaces.sql"
    ).read_text(encoding="utf-8")

    with psycopg.connect(database_url, autocommit=True) as conn:
        conn.execute(migration_sql, prepare=False)
        conn.execute(trader_migration, prepare=False)
        conn.execute(stock_migration, prepare=False)
        conn.execute(audit_sync_migration, prepare=False)
        conn.execute(sync_integrity_migration, prepare=False)
        conn.execute(function_search_path_migration, prepare=False)
        conn.execute(financial_immutability_migration, prepare=False)
        conn.execute(payment_allocation_concurrency_migration, prepare=False)
        conn.execute(auth_sessions_migration, prepare=False)
        conn.execute(google_auth_migration, prepare=False)
        conn.execute(workspace_list_migration, prepare=False)
        conn.execute("CREATE ROLE paddy_app_test NOLOGIN")
        # Supabase does not let the postgres login SET ROLE to a role
        # unless it has explicit membership, even when it created the role.
        conn.execute("GRANT paddy_app_test TO CURRENT_USER")
        conn.execute(
            "GRANT USAGE ON SCHEMA public, app_private TO paddy_app_test"
        )
        conn.execute(
            "GRANT SELECT, INSERT, UPDATE, DELETE "
            "ON ALL TABLES IN SCHEMA public TO paddy_app_test"
        )
        conn.execute("REVOKE ALL ON auth_sessions FROM paddy_app_test")
        conn.execute(
            "GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA app_private "
            "TO paddy_app_test"
        )
        conn.execute(
            "GRANT EXECUTE ON FUNCTION app_private.auth_login_google(TEXT, TEXT, TEXT, TIMESTAMPTZ) TO paddy_app_test"
        )
        conn.execute(
            "GRANT EXECUTE ON FUNCTION app_private.auth_session_user(TEXT) TO paddy_app_test"
        )
        conn.execute(
            "GRANT EXECUTE ON FUNCTION app_private.auth_logout(TEXT) TO paddy_app_test"
        )
        conn.execute(
            "GRANT EXECUTE ON FUNCTION app_private.auth_create_workspace(TEXT, TEXT, TEXT) TO paddy_app_test"
        )
        conn.execute(
            "GRANT EXECUTE ON FUNCTION app_private.auth_list_workspaces(TEXT) TO paddy_app_test"
        )

        assert conn.execute(
            "SELECT has_table_privilege('paddy_app_test', 'public.auth_sessions', 'SELECT')"
        ).fetchone() == (False,)

        # Google identity provisioning is keyed by stable provider subject,
        # never by email. A second login reuses the same local user.
        google_hash_1, google_hash_2 = "b" * 64, "c" * 64
        with conn.transaction():
            conn.execute("SET LOCAL ROLE paddy_app_test")
            first_login = conn.execute(
                """
                SELECT user_id, email, is_new, needs_workspace_setup
                FROM app_private.auth_login_google(
                    %s, %s, %s, now() + interval '30 days'
                )
                """,
                ("google-subject-A", "owner@example.com", google_hash_1),
            ).fetchone()
            assert first_login[1:] == ("owner@example.com", True, True)
            second_login = conn.execute(
                """
                SELECT user_id, email, is_new, needs_workspace_setup
                FROM app_private.auth_login_google(
                    %s, %s, %s, now() + interval '30 days'
                )
                """,
                ("google-subject-A", "changed@example.com", google_hash_2),
            ).fetchone()
            assert second_login == (
                first_login[0], "changed@example.com", False, True
            )
            same_email_new_google_account = conn.execute(
                """
                SELECT user_id, is_new, needs_workspace_setup
                FROM app_private.auth_login_google(
                    %s, %s, %s, now() + interval '30 days'
                )
                """,
                ("different-google-subject", "changed@example.com", "d" * 64),
            ).fetchone()
            assert same_email_new_google_account[0] != first_login[0]
            assert same_email_new_google_account[1:] == (True, True)
            conn.execute(
                "SELECT set_config('app.current_user_id', %s, true)",
                (str(first_login[0]),),
            )
            assert conn.execute(
                "SELECT count(*) FROM users WHERE id = %s",
                (first_login[0],),
            ).fetchone() == (1,)
            assert conn.execute(
                "SELECT user_id FROM app_private.auth_session_user(%s)",
                (google_hash_2,),
            ).fetchone() == (first_login[0],)
            assert conn.execute(
                "SELECT app_private.auth_session_user(%s)",
                (google_hash_1,),
            ).fetchone()[0] is not None
            workspace_id = conn.execute(
                """
                SELECT app_private.auth_create_workspace(%s, %s, %s)
                """,
                (google_hash_1, "My Farm", "farmer"),
            ).fetchone()[0]
            conn.execute(
                "SELECT set_config('app.current_workspace_id', %s, true)",
                (str(workspace_id),),
            )
            assert conn.execute(
                "SELECT owner_user_id, workspace_type FROM workspaces WHERE id = %s",
                (workspace_id,),
            ).fetchone() == (first_login[0], "farmer")
            assert conn.execute(
                """
                SELECT workspace_id, name, workspace_type, role
                FROM app_private.auth_list_workspaces(%s)
                """,
                (google_hash_1,),
            ).fetchall() == [
                (workspace_id, "My Farm", "farmer", "owner")
            ]
            with (
                pytest.raises(psycopg.errors.UniqueViolation),
                conn.transaction(),
            ):
                conn.execute(
                    "SELECT app_private.auth_create_workspace(%s, %s, %s)",
                    (google_hash_1, "Second Farm", "farmer"),
                )
            workspace_b = conn.execute(
                "SELECT app_private.auth_create_workspace(%s, %s, %s)",
                ("d" * 64, "Other Farm", "farmer"),
            ).fetchone()[0]
            assert conn.execute(
                "SELECT workspace_id FROM app_private.auth_list_workspaces(%s)",
                (google_hash_1,),
            ).fetchall() == [(workspace_id,)]
            assert conn.execute(
                "SELECT workspace_id FROM app_private.auth_list_workspaces(%s)",
                ("d" * 64,),
            ).fetchall() == [(workspace_b,)]
            assert conn.execute(
                "SELECT app_private.auth_logout(%s)", (google_hash_1,)
            ).fetchone() == (True,)
            assert conn.execute(
                "SELECT app_private.auth_session_user(%s)",
                (google_hash_1,),
            ).fetchone() is None

        # A disabled account cannot continue using an otherwise live session.
        conn.execute(
            "UPDATE users SET status = 'disabled' WHERE id = %s",
            (first_login[0],),
        )
        with conn.transaction():
            conn.execute("SET LOCAL ROLE paddy_app_test")
            assert conn.execute(
                "SELECT user_id FROM app_private.auth_session_user(%s)",
                (google_hash_2,),
            ).fetchone() is None

        user_a, user_b = uuid4(), uuid4()
        workspace_a, workspace_b = uuid4(), uuid4()
        party_a, party_b = uuid4(), uuid4()

        conn.execute(
            "INSERT INTO users (id, display_name) VALUES (%s, %s), (%s, %s)",
            (user_a, "User A", user_b, "User B"),
        )

        # Sessions store only a one-way digest and support explicit revocation.
        session_id, token_digest = uuid4(), "a" * 64
        conn.execute(
            """
            INSERT INTO auth_sessions (id, user_id, token_hash, expires_at)
            VALUES (%s, %s, %s, now() + interval '1 day')
            """,
            (session_id, user_a, token_digest),
        )
        assert conn.execute(
            "SELECT user_id, token_hash, revoked_at FROM auth_sessions WHERE id = %s",
            (session_id,),
        ).fetchone() == (user_a, token_digest, None)
        conn.execute(
            "UPDATE auth_sessions SET revoked_at = now() WHERE id = %s",
            (session_id,),
        )
        assert conn.execute(
            "SELECT revoked_at IS NOT NULL FROM auth_sessions WHERE id = %s",
            (session_id,),
        ).fetchone() == (True,)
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

        # Seed a real legacy allocation before migration 0009. The migration
        # must project this row into exactly one append-only backfill event.
        legacy_document_id, legacy_payment_id = uuid4(), uuid4()
        conn.execute(
            """
            INSERT INTO trade_documents
                (id, workspace_id, document_type, document_number, party_id,
                 currency, subtotal, deductions, total_amount, status,
                 confirmed_by, confirmed_at, client_mutation_id)
            VALUES (%s, %s, 'sale', 'LEGACY-BACKFILL-SALE', %s, 'PKR',
                    250, 0, 250, 'confirmed', %s, now(), %s)
            """,
            (legacy_document_id, workspace_a, party_a, user_a, uuid4()),
        )
        conn.execute(
            """
            INSERT INTO payments
                (id, workspace_id, payment_number, party_id, direction,
                 amount, currency, method, status, confirmed_by,
                 confirmed_at, client_mutation_id)
            VALUES (%s, %s, 'LEGACY-BACKFILL-PAY', %s, 'received',
                    175, 'PKR', 'cash', 'confirmed', %s, now(), %s)
            """,
            (legacy_payment_id, workspace_a, party_a, user_a, uuid4()),
        )
        legacy_allocation_id = uuid4()
        conn.execute(
            """
            INSERT INTO payment_allocations
                (id, workspace_id, payment_id, trade_document_id, allocated_amount)
            VALUES (%s, %s, %s, %s, 125)
            """,
            (legacy_allocation_id, workspace_a, legacy_payment_id, legacy_document_id),
        )

        # Apply the expand migration only after legacy data exists.
        conn.execute(financial_correction_migration, prepare=False)
        conn.execute(journal_reversal_migration, prepare=False)
        # Session migration already ran before the application role was created.
        conn.execute(
            "GRANT SELECT, INSERT ON payment_allocation_events TO paddy_app_test"
        )

        legacy_backfill = conn.execute(
            """
            SELECT payment_id, trade_document_id, event_type, amount, source,
                   actor_user_id, reason
            FROM payment_allocation_events
            WHERE source = 'legacy_backfill'
            """
        ).fetchall()
        assert legacy_backfill == [
            (
                legacy_payment_id, legacy_document_id, "allocate", 125,
                "legacy_backfill", None,
                f"Imported from immutable legacy payment_allocations row {legacy_allocation_id}",
            )
        ]
        legacy_totals = conn.execute(
            """
            SELECT
                (SELECT SUM(allocated_amount) FROM payment_allocations),
                (SELECT SUM(amount) FROM payment_allocation_events
                 WHERE source = 'legacy_backfill' AND event_type = 'allocate')
            """
        ).fetchone()
        assert legacy_totals == (125, 125)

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
            with (
                pytest.raises(psycopg.errors.InsufficientPrivilege),
                conn.transaction(),
            ):
                conn.execute(
                    """
                    INSERT INTO parties (workspace_id, party_type, display_name)
                    VALUES (%s, 'buyer', 'Unauthorized')
                    """,
                    (workspace_b,),
                )

        # Reuse the same physical connection for a second request. A
        # transaction-local workspace setting from request A must not leak.
        with conn.transaction():
            conn.execute("SET LOCAL ROLE paddy_app_test")
            conn.execute(
                "SELECT set_config('app.current_user_id', %s, true)",
                (str(user_b),),
            )
            # Deliberately omit app.current_workspace_id: request A's value
            # must have been cleared automatically at transaction end.
            # Assert the setting itself was cleared, not merely that RLS
            # happens to hide rows for this different user.
            workspace_context = conn.execute(
                "SELECT current_setting('app.current_workspace_id', true)"
            ).fetchone()
            assert workspace_context in ((None,), ('',))

            leaked_context_rows = conn.execute(
                "SELECT display_name FROM parties ORDER BY display_name"
            ).fetchall()
            assert leaked_context_rows == []

        # The same reused connection can then serve user B in workspace B.
        with conn.transaction():
            conn.execute("SET LOCAL ROLE paddy_app_test")
            conn.execute(
                "SELECT set_config('app.current_user_id', %s, true)",
                (str(user_b),),
            )
            conn.execute(
                "SELECT set_config('app.current_workspace_id', %s, true)",
                (str(workspace_b),),
            )
            visible_b = conn.execute(
                "SELECT display_name FROM parties ORDER BY display_name"
            ).fetchall()
            assert visible_b == [("Party B",)]

        # A posted journal entry must balance exactly in its currency.
        cash_account, sales_account = uuid4(), uuid4()
        conn.execute(
            """
            INSERT INTO ledger_accounts
                (id, workspace_id, account_code, account_name,
                 account_type, normal_balance)
            VALUES
                (%s, %s, '1000', 'Cash', 'asset', 'debit'),
                (%s, %s, '4000', 'Sales', 'income', 'credit')
            """,
            (cash_account, workspace_a, sales_account, workspace_a),
        )
        balanced_entry = uuid4()
        with conn.transaction():
            conn.execute(
                """
                INSERT INTO journal_entries
                    (id, workspace_id, entry_number, description, status,
                     client_mutation_id)
                VALUES (%s, %s, 'JE-1', 'Test balanced entry', 'draft', %s)
                """,
                (balanced_entry, workspace_a, uuid4()),
            )
            conn.execute(
                """
                INSERT INTO journal_lines
                    (workspace_id, journal_entry_id, line_number, account_id,
                     currency, debit, credit)
                VALUES
                    (%s, %s, 1, %s, 'PKR', 1000, 0),
                    (%s, %s, 2, %s, 'PKR', 0, 1000)
                """,
                (
                    workspace_a, balanced_entry, cash_account,
                    workspace_a, balanced_entry, sales_account,
                ),
            )
            conn.execute(
                """
                UPDATE journal_entries
                SET status = 'posted', posted_by = %s, posted_at = now()
                WHERE id = %s
                """,
                (user_a, balanced_entry),
            )

        # A valid reversal is a separately posted journal with every
        # account/currency/party debit and credit side exactly swapped.
        reversal_entry = uuid4()
        with conn.transaction():
            conn.execute(
                """
                INSERT INTO journal_entries
                    (id, workspace_id, entry_number, description, status,
                     client_mutation_id, reversal_of_id)
                VALUES (%s, %s, 'JE-REV-1', 'Exact reversal', 'draft', %s, %s)
                """,
                (reversal_entry, workspace_a, uuid4(), balanced_entry),
            )
            conn.execute(
                """
                INSERT INTO journal_lines
                    (workspace_id, journal_entry_id, line_number, account_id,
                     currency, debit, credit)
                VALUES
                    (%s, %s, 1, %s, 'PKR', 0, 1000),
                    (%s, %s, 2, %s, 'PKR', 1000, 0)
                """,
                (
                    workspace_a, reversal_entry, cash_account,
                    workspace_a, reversal_entry, sales_account,
                ),
            )
            conn.execute(
                """
                UPDATE journal_entries
                SET status = 'posted', posted_by = %s, posted_at = now()
                WHERE id = %s
                """,
                (user_a, reversal_entry),
            )

        # A balanced entry that repeats the original sides is not a reversal.
        bad_reversal_entry = uuid4()
        with pytest.raises(psycopg.errors.UniqueViolation), conn.transaction():
            conn.execute(
                """
                INSERT INTO journal_entries
                    (id, workspace_id, entry_number, description, status,
                     client_mutation_id, reversal_of_id)
                VALUES (%s, %s, 'JE-REV-BAD', 'Incorrect reversal', 'draft', %s, %s)
                """,
                (bad_reversal_entry, workspace_a, uuid4(), balanced_entry),
            )
            conn.execute(
                """
                INSERT INTO journal_lines
                    (workspace_id, journal_entry_id, line_number, account_id,
                     currency, debit, credit)
                VALUES
                    (%s, %s, 1, %s, 'PKR', 1000, 0),
                    (%s, %s, 2, %s, 'PKR', 0, 1000)
                """,
                (
                    workspace_a, bad_reversal_entry, cash_account,
                    workspace_a, bad_reversal_entry, sales_account,
                ),
            )
            conn.execute(
                """
                UPDATE journal_entries
                SET status = 'posted', posted_by = %s, posted_at = now()
                WHERE id = %s
                """,
                (user_a, bad_reversal_entry),
            )

        # An unbalanced draft journal cannot be posted at transaction commit.
        unbalanced_entry = uuid4()
        with pytest.raises(psycopg.errors.CheckViolation), conn.transaction():
            conn.execute(
                """
                INSERT INTO journal_entries
                    (id, workspace_id, entry_number, description, status,
                     client_mutation_id)
                VALUES (%s, %s, 'JE-2', 'Test unbalanced entry', 'draft', %s)
                """,
                (unbalanced_entry, workspace_a, uuid4()),
            )
            conn.execute(
                """
                INSERT INTO journal_lines
                    (workspace_id, journal_entry_id, line_number, account_id,
                     currency, debit, credit)
                VALUES (%s, %s, 1, %s, 'PKR', 500, 0)
                """,
                (workspace_a, unbalanced_entry, cash_account),
            )
            conn.execute(
                """
                UPDATE journal_entries
                SET status = 'posted', posted_by = %s, posted_at = now()
                WHERE id = %s
                """,
                (user_a, unbalanced_entry),
            )

        # Payment allocations may never exceed the payment's face value.
        document_id, payment_id = uuid4(), uuid4()
        conn.execute(
            """
            INSERT INTO trade_documents
                (id, workspace_id, document_type, document_number,
                 party_id, subtotal, deductions, total_amount, status,
                 confirmed_by, confirmed_at, client_mutation_id)
            VALUES (%s, %s, 'sale', 'SALE-1', %s, 100, 0, 100, 'confirmed',
                    %s, now(), %s)
            """,
            (document_id, workspace_a, party_a, user_a, uuid4()),
        )
        conn.execute(
            """
            INSERT INTO payments
                (id, workspace_id, payment_number, party_id, direction,
                 amount, method, status, confirmed_by, confirmed_at,
                 client_mutation_id)
            VALUES (%s, %s, 'PAY-1', %s, 'received', 100, 'cash',
                    'confirmed', %s, now(), %s)
            """,
            (payment_id, workspace_a, party_a, user_a, uuid4()),
        )
        with pytest.raises(psycopg.errors.CheckViolation), conn.transaction():
            conn.execute(
                """
                INSERT INTO payment_allocations
                    (workspace_id, payment_id, trade_document_id, allocated_amount)
                VALUES (%s, %s, %s, 110)
                """,
                (workspace_a, payment_id, document_id),
            )

        conn.execute(
            """
            INSERT INTO payment_allocations
                (workspace_id, payment_id, trade_document_id, allocated_amount)
            VALUES (%s, %s, %s, 50)
            """,
            (workspace_a, payment_id, document_id),
        )

        # Two concurrent allocations must serialize on the same payment row.
        concurrent_payment_id = uuid4()
        concurrent_document_id = uuid4()
        conn.execute(
            """
            INSERT INTO trade_documents
                (id, workspace_id, document_type, document_number,
                 party_id, subtotal, deductions, total_amount, status,
                 confirmed_by, confirmed_at, client_mutation_id)
            VALUES (%s, %s, 'sale', 'SALE-CONCURRENT', %s, 100, 0, 100,
                    'confirmed', %s, now(), %s)
            """,
            (concurrent_document_id, workspace_a, party_a, user_a, uuid4()),
        )
        conn.execute(
            """
            INSERT INTO payments
                (id, workspace_id, payment_number, party_id, direction,
                 amount, method, status, confirmed_by, confirmed_at,
                 client_mutation_id)
            VALUES (%s, %s, 'PAY-CONCURRENT', %s, 'received', 100, 'cash',
                    'confirmed', %s, now(), %s)
            """,
            (concurrent_payment_id, workspace_a, party_a, user_a, uuid4()),
        )
        allocation_barrier = threading.Barrier(2)
        allocation_results: list[str] = []
        allocation_result_lock = threading.Lock()

        def concurrent_allocate(target_document_id) -> None:
            try:
                with psycopg.connect(database_url) as allocation_conn:
                    allocation_barrier.wait(timeout=10)
                    allocation_conn.execute(
                        """
                        INSERT INTO payment_allocations
                            (workspace_id, payment_id, trade_document_id,
                             allocated_amount)
                        VALUES (%s, %s, %s, 60)
                        """,
                        (workspace_a, concurrent_payment_id, target_document_id),
                    )
                result = "committed"
            except psycopg.errors.CheckViolation:
                result = "rejected"
            with allocation_result_lock:
                allocation_results.append(result)

        allocation_threads = [
            threading.Thread(target=concurrent_allocate, args=(target_id,))
            for target_id in (document_id, concurrent_document_id)
        ]
        for allocation_thread in allocation_threads:
            allocation_thread.start()
        for allocation_thread in allocation_threads:
            allocation_thread.join(timeout=20)
        assert all(not thread.is_alive() for thread in allocation_threads)
        assert sorted(allocation_results) == ["committed", "rejected"]
        concurrent_total = conn.execute(
            "SELECT COALESCE(SUM(allocated_amount), 0) FROM payment_allocations "
            "WHERE payment_id = %s",
            (concurrent_payment_id,),
        ).fetchone()
        assert concurrent_total == (60,)

 
        # Append-only allocation events support partial allocation and bounded reversal.
        event_payment_id, event_document_id = uuid4(), uuid4()
        conn.execute(
            """
            INSERT INTO trade_documents
                (id, workspace_id, document_type, document_number, party_id,
                 subtotal, deductions, total_amount, status, confirmed_by,
                 confirmed_at, client_mutation_id)
            VALUES (%s, %s, 'sale', 'SALE-EVENT', %s, 100, 0, 100,
                    'confirmed', %s, now(), %s)
            """,
            (event_document_id, workspace_a, party_a, user_a, uuid4()),
        )
        conn.execute(
            """
            INSERT INTO payments
                (id, workspace_id, payment_number, party_id, direction, amount,
                 method, status, confirmed_by, confirmed_at, client_mutation_id)
            VALUES (%s, %s, 'PAY-EVENT', %s, 'received', 100, 'cash',
                    'confirmed', %s, now(), %s)
            """,
            (event_payment_id, workspace_a, party_a, user_a, uuid4()),
        )
        allocation_event_id = uuid4()
        conn.execute(
            """
            INSERT INTO payment_allocation_events
                (id, workspace_id, payment_id, trade_document_id, event_type,
                 amount, client_mutation_id, actor_user_id, reason)
            VALUES (%s, %s, %s, %s, 'allocate', 70, %s, %s, 'Initial partial allocation')
            """,
            (allocation_event_id, workspace_a, event_payment_id,
             event_document_id, uuid4(), user_a),
        )
        conn.execute(
            """
            INSERT INTO payment_allocation_events
                (workspace_id, payment_id, trade_document_id, event_type,
                 amount, reverses_event_id, client_mutation_id, actor_user_id, reason)
            VALUES (%s, %s, %s, 'reverse', 20, %s, %s, %s, 'Correct partial allocation')
            """,
            (workspace_a, event_payment_id, event_document_id,
             allocation_event_id, uuid4(), user_a),
        )
        # Remaining net capacity is 50 on the original allocation and 80 overall.
        conn.execute(
            """
            INSERT INTO payment_allocation_events
                (workspace_id, payment_id, trade_document_id, event_type,
                 amount, client_mutation_id, actor_user_id, reason)
            VALUES (%s, %s, %s, 'allocate', 30, %s, %s, 'Second partial allocation')
            """,
            (workspace_a, event_payment_id, event_document_id, uuid4(), user_a),
        )
        with pytest.raises(psycopg.errors.CheckViolation):
            conn.execute(
                """
                INSERT INTO payment_allocation_events
                    (workspace_id, payment_id, trade_document_id, event_type,
                     amount, reverses_event_id, client_mutation_id, actor_user_id, reason)
                VALUES (%s, %s, %s, 'reverse', 60, %s, %s, %s, 'Excess reversal')
                """,
                (workspace_a, event_payment_id, event_document_id,
                 allocation_event_id, uuid4(), user_a),
            )
        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "UPDATE payment_allocation_events SET amount = 1 WHERE id = %s",
                (allocation_event_id,),
            )
        event_net = conn.execute(
            """
            SELECT SUM(CASE WHEN event_type = 'allocate' THEN amount ELSE -amount END)
            FROM payment_allocation_events WHERE payment_id = %s
            """,
            (event_payment_id,),
        ).fetchone()
        assert event_net == (80,)

        # The application service must write the allocation and audit row
        # atomically, safely replay identical requests, and reject key reuse.
        service_mutation_id = uuid4()
        with conn.transaction():
            conn.execute("SET LOCAL ROLE paddy_app_test")
            created_event = record_payment_allocation_event(
                conn,
                workspace_id=workspace_a,
                actor_user_id=user_a,
                payment_id=event_payment_id,
                trade_document_id=event_document_id,
                amount="10.00",
                client_mutation_id=service_mutation_id,
                reason="Service integration allocation",
            )
            assert created_event.replayed is False
            replayed_event = record_payment_allocation_event(
                conn,
                workspace_id=workspace_a,
                actor_user_id=user_a,
                payment_id=event_payment_id,
                trade_document_id=event_document_id,
                amount=10,
                client_mutation_id=service_mutation_id,
                reason="Service integration allocation",
            )
            assert replayed_event.id == created_event.id
            assert replayed_event.replayed is True
            with pytest.raises(IdempotencyConflict):
                record_payment_allocation_event(
                    conn,
                    workspace_id=workspace_a,
                    actor_user_id=user_a,
                    payment_id=event_payment_id,
                    trade_document_id=event_document_id,
                    amount=11,
                    client_mutation_id=service_mutation_id,
                    reason="Changed payload must not replay",
                )
            event_count = conn.execute(
                "SELECT count(*) FROM payment_allocation_events "
                "WHERE workspace_id = %s AND client_mutation_id = %s",
                (workspace_a, service_mutation_id),
            ).fetchone()
            audit_count = conn.execute(
                "SELECT count(*) FROM audit_events "
                "WHERE workspace_id = %s AND client_mutation_id = %s",
                (workspace_a, service_mutation_id),
            ).fetchone()
            assert event_count == (1,)
            assert audit_count == (1,)

        # Concurrent retries with one mutation key must converge on one event.
        concurrent_mutation_id = uuid4()
        service_barrier = threading.Barrier(2)
        service_results: list[tuple[object, bool] | str] = []
        service_results_lock = threading.Lock()

        def concurrent_service_retry() -> None:
            try:
                with (
                    psycopg.connect(database_url) as service_conn,
                    service_conn.transaction(),
                ):
                    service_conn.execute("SET LOCAL ROLE paddy_app_test")
                    service_barrier.wait(timeout=10)
                    result = record_payment_allocation_event(
                        service_conn,
                        workspace_id=workspace_a,
                        actor_user_id=user_a,
                        payment_id=event_payment_id,
                        trade_document_id=event_document_id,
                        amount=5,
                        client_mutation_id=concurrent_mutation_id,
                        reason="Concurrent retry integration test",
                    )
                value: tuple[object, bool] | str = (result.id, result.replayed)
            except (psycopg.Error, threading.BrokenBarrierError, TimeoutError) as exc:
                value = f"{type(exc).__name__}: {exc}"
            with service_results_lock:
                service_results.append(value)

        service_threads = [
            threading.Thread(target=concurrent_service_retry) for _ in range(2)
        ]
        for service_thread in service_threads:
            service_thread.start()
        for service_thread in service_threads:
            service_thread.join(timeout=20)
        assert all(not thread.is_alive() for thread in service_threads)
        assert len(service_results) == 2
        assert all(not isinstance(result, str) for result in service_results), service_results
        service_ids = {result[0] for result in service_results if not isinstance(result, str)}
        replay_states = sorted(result[1] for result in service_results if not isinstance(result, str))
        assert len(service_ids) == 1
        assert replay_states == [False, True]

        # A user outside the target workspace cannot use the service.
        with conn.transaction():
            conn.execute("SET LOCAL ROLE paddy_app_test")
            with pytest.raises(AllocationPermissionDenied):
                record_payment_allocation_event(
                    conn,
                    workspace_id=workspace_a,
                    actor_user_id=user_b,
                    payment_id=event_payment_id,
                    trade_document_id=event_document_id,
                    amount=1,
                    client_mutation_id=uuid4(),
                    reason="Unauthorized actor",
                )

        # If audit insertion fails, the event insert must roll back too.
        rollback_mutation_id = uuid4()
        conn.execute(
            """
            INSERT INTO audit_events
                (workspace_id, actor_user_id, entity_type, entity_id,
                 action, after_data, reason, client_mutation_id)
            VALUES (%s, %s, 'test', %s, 'create', '{}'::jsonb,
                    'Pre-existing mutation key', %s)
            """,
            (workspace_a, user_a, uuid4(), rollback_mutation_id),
        )
        with conn.transaction():
            conn.execute("SET LOCAL ROLE paddy_app_test")
            with pytest.raises(psycopg.errors.UniqueViolation):
                record_payment_allocation_event(
                    conn,
                    workspace_id=workspace_a,
                    actor_user_id=user_a,
                    payment_id=event_payment_id,
                    trade_document_id=event_document_id,
                    amount=1,
                    client_mutation_id=rollback_mutation_id,
                    reason="Audit failure rollback test",
                )
            rolled_back_event = conn.execute(
                "SELECT count(*) FROM payment_allocation_events "
                "WHERE workspace_id = %s AND client_mutation_id = %s",
                (workspace_a, rollback_mutation_id),
            ).fetchone()
            assert rolled_back_event == (0,)

        # Allocation events must never combine amounts in different currencies.
        currency_mismatch_document_id = uuid4()
        conn.execute(
            """
            INSERT INTO trade_documents
                (id, workspace_id, document_type, document_number, party_id,
                 currency, subtotal, deductions, total_amount, status,
                 confirmed_by, confirmed_at, client_mutation_id)
            VALUES (%s, %s, 'sale', 'SALE-USD-MISMATCH', %s, 'USD',
                    100, 0, 100, 'confirmed', %s, now(), %s)
            """,
            (currency_mismatch_document_id, workspace_a, party_a, user_a, uuid4()),
        )
        with pytest.raises(psycopg.errors.CheckViolation), conn.transaction():
            conn.execute(
                """
                INSERT INTO payment_allocation_events
                    (workspace_id, payment_id, trade_document_id, event_type,
                     amount, client_mutation_id, actor_user_id, reason)
                VALUES (%s, %s, %s, 'allocate', 1, %s, %s, 'Currency mismatch test')
                """,
                (workspace_a, event_payment_id, currency_mismatch_document_id,
                 uuid4(), user_a),
            )

        # Stock on hand is derived from immutable, confirmed-document movements.
        unit_id, godown_id = uuid4(), uuid4()
        conn.execute(
            """
            INSERT INTO unit_definitions
                (id, workspace_id, code, display_name, dimension, base_unit_code)
            VALUES (%s, %s, 'KG', 'Kilogram', 'mass', 'KG')
            """,
            (unit_id, workspace_a),
        )
        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                """
                INSERT INTO trade_document_lines
                    (workspace_id, document_id, line_number, item_description,
                     quantity, unit_id, rate, rate_unit_id, line_amount)
                VALUES (%s, %s, 1, 'Paddy', 10, %s, 5, %s, 50)
                """,
                (workspace_a, document_id, unit_id, unit_id),
            )
        conn.execute(
            """
            INSERT INTO godowns (id, workspace_id, name)
            VALUES (%s, %s, 'Main godown')
            """,
            (godown_id, workspace_a),
        )
        purchase_id, purchase_line_id = uuid4(), uuid4()
        conn.execute(
            """
            INSERT INTO trade_documents
                (id, workspace_id, document_type, document_number, party_id,
                 godown_id, subtotal, deductions, total_amount, status,
                 client_mutation_id)
            VALUES (%s, %s, 'purchase', 'PUR-1', %s, %s, 500, 0, 500,
                    'draft', %s)
            """,
            (purchase_id, workspace_a, party_a, godown_id, uuid4()),
        )
        conn.execute(
            """
            INSERT INTO trade_document_lines
                (id, workspace_id, document_id, line_number, item_description,
                 quantity, unit_id, rate, rate_unit_id, line_amount)
            VALUES (%s, %s, %s, 1, 'Paddy', 50, %s, 10, %s, 500)
            """,
            (purchase_line_id, workspace_a, purchase_id, unit_id, unit_id),
        )
        conn.execute(
            """
            UPDATE trade_documents
            SET status = 'confirmed', confirmed_by = %s, confirmed_at = now()
            WHERE id = %s
            """,
            (user_a, purchase_id),
        )
        stock_id = uuid4()
        conn.execute(
            """
            INSERT INTO stock_movements
                (id, workspace_id, godown_id, movement_type, item_description,
                 quantity, unit_id, trade_document_line_id, client_mutation_id)
            VALUES (%s, %s, %s, 'purchase_receipt', 'Paddy', 50, %s, %s, %s)
            """,
            (stock_id, workspace_a, godown_id, unit_id, purchase_line_id, uuid4()),
        )
        on_hand = conn.execute(
            """
            SELECT quantity_on_hand FROM stock_on_hand
            WHERE workspace_id = %s AND godown_id = %s
              AND item_description = 'Paddy' AND unit_id = %s
            """,
            (workspace_a, godown_id, unit_id),
        ).fetchone()
        assert on_hand == (50,)
        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "UPDATE stock_movements SET quantity = 40 WHERE id = %s",
                (stock_id,),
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

        # Offline retries are idempotent for a device/client operation pair.
        device_id, operation_id = uuid4(), uuid4()
        conn.execute(
            """
            INSERT INTO devices (id, user_id, label)
            VALUES (%s, %s, 'Test phone')
            """,
            (device_id, user_a),
        )
        sync_values = (
            workspace_a, user_a, device_id, operation_id,
            "create", "trade_document",
        )
        conn.execute(
            """
            INSERT INTO sync_operations
                (workspace_id, user_id, device_id, client_operation_id,
                 operation_type, entity_type)
            VALUES (%s, %s, %s, %s, %s, %s)
            """,
            sync_values,
        )
        with pytest.raises(psycopg.errors.UniqueViolation):
            conn.execute(
                """
                INSERT INTO sync_operations
                    (workspace_id, user_id, device_id, client_operation_id,
                     operation_type, entity_type)
                VALUES (%s, %s, %s, %s, %s, %s)
                """,
                sync_values,
            )

        # Processed sync operations cannot be silently rewritten.
        conn.execute(
            """
            UPDATE sync_operations
            SET status = 'accepted', processed_at = now()
            WHERE workspace_id = %s AND device_id = %s
              AND client_operation_id = %s
            """,
            (workspace_a, device_id, operation_id),
        )
        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                """
                UPDATE sync_operations SET payload = '{"amount":999}'
                WHERE workspace_id = %s AND device_id = %s
                  AND client_operation_id = %s
                """,
                (workspace_a, device_id, operation_id),
            )

        # Revoking a device removes its access to previously queued sync rows.
        conn.execute(
            "UPDATE devices SET revoked_at = now() WHERE id = %s",
            (device_id,),
        )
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
            assert conn.execute(
                "SELECT id FROM sync_operations WHERE device_id = %s",
                (device_id,),
            ).fetchall() == []
            with (
                pytest.raises(psycopg.errors.InsufficientPrivilege),
                conn.transaction(),
            ):
                conn.execute(
                    """
                    INSERT INTO sync_operations
                        (workspace_id, user_id, device_id, client_operation_id,
                         operation_type, entity_type)
                    VALUES (%s, %s, %s, %s, 'create', 'trade_document')
                    """,
                    (workspace_a, user_a, device_id, uuid4()),
                )

        # Audit events are append-only; corrections require new events.
        audit_id = uuid4()
        conn.execute(
            """
            INSERT INTO audit_events
                (id, workspace_id, actor_user_id, entity_type, entity_id, action,
                 after_data)
            VALUES (%s, %s, %s, 'trade_document', %s, 'create', '{"status":"draft"}')
            """,
            (audit_id, workspace_a, user_a, uuid4()),
        )
        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "UPDATE audit_events SET action = 'update' WHERE id = %s",
                (audit_id,),
            )


        # Financial correction safeguards: confirmed records must be corrected
        # through explicit reversal/adjustment workflows, never overwritten.
        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "UPDATE journal_entries SET description = 'silently edited' "
                "WHERE id = %s",
                (balanced_entry,),
            )

        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "UPDATE journal_lines SET debit = 900 "
                "WHERE journal_entry_id = %s AND line_number = 1",
                (balanced_entry,),
            )

        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                """
                INSERT INTO journal_lines
                    (workspace_id, journal_entry_id, line_number, account_id,
                     currency, debit, credit)
                VALUES (%s, %s, 3, %s, 'PKR', 10, 0)
                """,
                (workspace_a, balanced_entry, cash_account),
            )

        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "DELETE FROM journal_entries WHERE id = %s",
                (balanced_entry,),
            )

        # A confirmed sale's financial values and identity are historical facts.
        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "UPDATE trade_documents SET total_amount = 999 "
                "WHERE id = %s",
                (document_id,),
            )

        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "DELETE FROM trade_documents WHERE id = %s",
                (document_id,),
            )

        # A confirmed payment cannot be edited or cancelled in place.
        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "UPDATE payments SET amount = 99 WHERE id = %s",
                (payment_id,),
            )

        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "UPDATE payment_allocations SET allocated_amount = 60 "
                "WHERE payment_id = %s",
                (payment_id,),
            )

        with pytest.raises(psycopg.errors.ObjectNotInPrerequisiteState):
            conn.execute(
                "DELETE FROM payment_allocations WHERE payment_id = %s",
                (payment_id,),
            )
