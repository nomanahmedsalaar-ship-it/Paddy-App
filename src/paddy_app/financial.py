"""Transactional payment-allocation event service.

Callers must pass actor/workspace IDs from verified server-side auth context.
The connection must use the restricted application role (never a table owner or
BYPASSRLS role). The caller owns the outer transaction; event and audit writes
therefore commit or roll back together.
"""
from __future__ import annotations

from dataclasses import dataclass
from decimal import Decimal, InvalidOperation
from uuid import UUID

from psycopg import Connection
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb


class AllocationInputError(ValueError):
    """The requested allocation mutation is malformed."""


class IdempotencyConflict(ValueError):
    """A mutation key was reused with a different operation."""


class AllocationPermissionDenied(PermissionError):
    """The actor is not allowed to change workspace financial records."""


@dataclass(frozen=True, slots=True)
class AllocationEventResult:
    id: UUID
    workspace_id: UUID
    payment_id: UUID
    trade_document_id: UUID
    event_type: str
    amount: Decimal
    client_mutation_id: UUID
    replayed: bool


def _positive_amount(value: Decimal | int | str) -> Decimal:
    try:
        amount = Decimal(value)
    except (InvalidOperation, TypeError, ValueError) as exc:
        raise AllocationInputError("Amount must be a valid decimal") from exc
    if not amount.is_finite() or amount <= 0 or amount.as_tuple().exponent < -2:
        raise AllocationInputError("Amount must be positive with at most 2 decimals")
    return amount


def record_payment_allocation_event(
    connection: Connection,
    *,
    workspace_id: UUID,
    actor_user_id: UUID,
    payment_id: UUID,
    trade_document_id: UUID,
    amount: Decimal | int | str,
    client_mutation_id: UUID,
    reason: str,
    reverses_event_id: UUID | None = None,
) -> AllocationEventResult:
    """Insert an allocation/reversal and its audit event atomically.

    RLS context is transaction-local. Repeating the same key and exact payload
    returns the original event; reusing it for different data is rejected.
    Database triggers perform parent locking and financial limit validation.
    """
    normalized_amount = _positive_amount(amount)
    normalized_reason = reason.strip() if isinstance(reason, str) else ""
    if not normalized_reason:
        raise AllocationInputError("A correction reason is required")
    event_type = "reverse" if reverses_event_id is not None else "allocate"

    with connection.transaction():
        connection.execute(
            "SELECT set_config('app.current_user_id', %s, true)",
            (str(actor_user_id),),
        )
        connection.execute(
            "SELECT set_config('app.current_workspace_id', %s, true)",
            (str(workspace_id),),
        )

        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute(
                """
                SELECT role
                FROM workspace_members
                WHERE workspace_id = %s AND user_id = %s AND status = 'active'
                """,
                (workspace_id, actor_user_id),
            )
            membership = cursor.fetchone()
            if membership is None or membership["role"] not in {
                "owner", "manager", "accountant", "munshi"
            }:
                raise AllocationPermissionDenied(
                    "Actor cannot change financial records in this workspace"
                )

            cursor.execute(
                """
                SELECT id, workspace_id, payment_id, trade_document_id,
                       event_type, amount, client_mutation_id, actor_user_id,
                       reason, reverses_event_id
                FROM payment_allocation_events
                WHERE workspace_id = %s AND client_mutation_id = %s
                """,
                (workspace_id, client_mutation_id),
            )
            existing = cursor.fetchone()
            if existing is not None:
                expected = (
                    payment_id, trade_document_id, event_type, normalized_amount,
                    actor_user_id, normalized_reason, reverses_event_id,
                )
                actual = (
                    existing["payment_id"], existing["trade_document_id"],
                    existing["event_type"], existing["amount"],
                    existing["actor_user_id"], existing["reason"],
                    existing["reverses_event_id"],
                )
                if actual != expected:
                    raise IdempotencyConflict(
                        "Mutation key already belongs to a different operation"
                    )
                return AllocationEventResult(
                    id=existing["id"],
                    workspace_id=existing["workspace_id"],
                    payment_id=existing["payment_id"],
                    trade_document_id=existing["trade_document_id"],
                    event_type=existing["event_type"],
                    amount=existing["amount"],
                    client_mutation_id=existing["client_mutation_id"],
                    replayed=True,
                )

            cursor.execute(
                """
                INSERT INTO payment_allocation_events (
                    workspace_id, payment_id, trade_document_id, event_type,
                    amount, reverses_event_id, client_mutation_id,
                    actor_user_id, reason, source
                )
                VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, 'user')
                RETURNING id, workspace_id, payment_id, trade_document_id,
                          event_type, amount, client_mutation_id
                """,
                (
                    workspace_id, payment_id, trade_document_id, event_type,
                    normalized_amount, reverses_event_id, client_mutation_id,
                    actor_user_id, normalized_reason,
                ),
            )
            created = cursor.fetchone()
            cursor.execute(
                """
                INSERT INTO audit_events (
                    workspace_id, actor_user_id, entity_type, entity_id,
                    action, after_data, reason, client_mutation_id
                )
                VALUES (%s, %s, 'payment_allocation_event', %s, %s, %s, %s, %s)
                """,
                (
                    workspace_id, actor_user_id, created["id"],
                    "reverse" if event_type == "reverse" else "create",
                    Jsonb({
                        "payment_id": str(payment_id),
                        "trade_document_id": str(trade_document_id),
                        "event_type": event_type,
                        "amount": str(normalized_amount),
                        "reverses_event_id": (
                            str(reverses_event_id) if reverses_event_id else None
                        ),
                    }),
                    normalized_reason, client_mutation_id,
                )."""


class IdempotencyConflict(ValueError):
    """A mutation key was reused with a different operation."""


@dataclass(frozen=True, slots=True)
class AllocationEventResult:
    id: UUID
    workspace_id: UUID
    payment_id: UUID
    trade_document_id: UUID
    event_type: str
    amount: Decimal
    client_mutation_id: UUID
    replayed: bool


def _positive_amount(value: Decimal | int | str) -> Decimal:
    try:
        amount = Decimal(value)
    except (InvalidOperation, TypeError, ValueError) as exc:
        raise AllocationInputError("Amount must be a valid decimal") from exc
    if not amount.is_finite() or amount <= 0 or amount.as_tuple().exponent < -2:
        raise AllocationInputError("Amount must be positive with at most 2 decimals")
    return amount


def record_payment_allocation_event(
    connection: Connection,
    *,
    workspace_id: UUID,
    actor_user_id: UUID,
    payment_id: UUID,
    trade_document_id: UUID,
    amount: Decimal | int | str,
    client_mutation_id: UUID,
    reason: str,
    reverses_event_id: UUID | None = None,
) -> AllocationEventResult:
    """Insert an allocation/reversal and its audit event atomically.

    RLS context is transaction-local. Repeating the same key and exact payload
    returns the original event; reusing it for different data is rejected.
    Database triggers perform parent locking and financial limit validation.
    """
    normalized_amount = _positive_amount(amount)
    normalized_reason = reason.strip() if isinstance(reason, str) else ""
    if not normalized_reason:
        raise AllocationInputError("A correction reason is required")
    event_type = "reverse" if reverses_event_id is not None else "allocate"

    with connection.transaction():
        connection.execute(
            "SELECT set_config('app.current_user_id', %s, true)",
            (str(actor_user_id),),
        )
        connection.execute(
            "SELECT set_config('app.current_workspace_id', %s, true)",
            (str(workspace_id),),
        )

        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute(
                """
                SELECT id, workspace_id, payment_id, trade_document_id,
                       event_type, amount, client_mutation_id, actor_user_id,
                       reason, reverses_event_id
                FROM payment_allocation_events
                WHERE workspace_id = %s AND client_mutation_id = %s
                """,
                (workspace_id, client_mutation_id),
            )
            existing = cursor.fetchone()
            if existing is not None:
                expected = (
                    payment_id, trade_document_id, event_type, normalized_amount,
                    actor_user_id, normalized_reason, reverses_event_id,
                )
                actual = (
                    existing["payment_id"], existing["trade_document_id"],
                    existing["event_type"], existing["amount"],
                    existing["actor_user_id"], existing["reason"],
                    existing["reverses_event_id"],
                )
                if actual != expected:
                    raise IdempotencyConflict(
                        "Mutation key already belongs to a different operation"
                    )
                return AllocationEventResult(
                    id=existing["id"],
                    workspace_id=existing["workspace_id"],
                    payment_id=existing["payment_id"],
                    trade_document_id=existing["trade_document_id"],
                    event_type=existing["event_type"],
                    amount=existing["amount"],
                    client_mutation_id=existing["client_mutation_id"],
                    replayed=True,
                )

            cursor.execute(
                """
                INSERT INTO payment_allocation_events (
                    workspace_id, payment_id, trade_document_id, event_type,
                    amount, reverses_event_id, client_mutation_id,
                    actor_user_id, reason, source
                )
                VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, 'user')
                RETURNING id, workspace_id, payment_id, trade_document_id,
                          event_type, amount, client_mutation_id
                """,
                (
                    workspace_id, payment_id, trade_document_id, event_type,
                    normalized_amount, reverses_event_id, client_mutation_id,
                    actor_user_id, normalized_reason,
                ),
            )
            created = cursor.fetchone()
            cursor.execute(
                """
                INSERT INTO audit_events (
                    workspace_id, actor_user_id, entity_type, entity_id,
                    action, after_data, reason, client_mutation_id
                )
                VALUES (%s, %s, 'payment_allocation_event', %s, %s, %s, %s, %s)
                """,
                (
                    workspace_id, actor_user_id, created["id"],
                    "reverse" if event_type == "reverse" else "create",
                    {
                        "payment_id": str(payment_id),
                        "trade_document_id": str(trade_document_id),
                        "event_type": event_type,
                        "amount": str(normalized_amount),
                        "reverses_event_id": (
                            str(reverses_event_id) if reverses_event_id else None
                        ),
                    Jsonb({
                        "payment_id": str(payment_id),
                        "trade_document_id": str(trade_document_id),
                        "event_type": event_type,
                        "amount": str(normalized_amount),
                        "reverses_event_id": (
                            str(reverses_event_id) if reverses_event_id else None
                        ),
                    }),
                    normalized_reason, client_mutation_id,
                ),
            )

    return AllocationEventResult(
        id=created["id"],
        workspace_id=created["workspace_id"],
        payment_id=created["payment_id"],
        trade_document_id=created["trade_document_id"],
        event_type=created["event_type"],
        amount=created["amount"],
        client_mutation_id=created["client_mutation_id"],
        replayed=False,
    )
