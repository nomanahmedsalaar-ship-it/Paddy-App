# Financial Corrections and Payment Allocation Event Design

Status: proposed design for review; not a production migration.

## Goals

- Preserve every confirmed payment, allocation, posted journal entry, and historical document unchanged.
- Represent corrections as new, traceable events.
- Support one payment split across many documents and multiple partial allocations to the same document.
- Make retries idempotent and concurrent allocation attempts safe.
- Keep every write tenant-scoped and auditable in the same transaction.

## Payment allocation model

Introduce an append-only `payment_allocation_events` table. Each event belongs to one workspace, payment, and confirmed trade document and contains:

- `id`, `workspace_id`, `payment_id`, `trade_document_id`
- `event_type`: `allocate` or `reverse`
- positive `amount` and payment currency snapshot
- `reverses_event_id` for a reversal (same workspace; references an earlier allocation event)
- `client_mutation_id` unique per workspace and payment (retry key)
- `actor_user_id`, `reason`, `created_at`, optional request/correlation ID

An allocation event increases the net allocated amount. A reversal event decreases the un-reversed amount of exactly one prior allocation event. A reversal must not exceed that allocation's remaining unreversed amount. Reversal events themselves cannot be reversed; a mistaken reversal is corrected by a new allocation event with a fresh reason and idempotency key.

The existing `payment_allocations` table remains intact during the expand phase. Existing rows are backfilled one-for-one as `allocate` events with a deterministic migration idempotency key and a migration/system actor marker that is explicitly allowed by the schema. The old rows are not deleted or rewritten. After backfill, compare row counts and per-payment/per-document sums before switching reads. Only a later contract migration may retire the old table, and only after all deployed clients/services have switched.

## Concurrency and amount limits

Every event insert locks the parent payment row first, then the target trade document row, in a consistent lock order. Under those locks, validate:

1. Payment and document belong to the same workspace and party.
2. Direction matches document type; currency matches.
3. Payment and document are in eligible confirmed states.
4. Net allocations for the payment do not exceed the payment amount.
5. Net allocations against the document do not exceed its remaining collectible amount, unless an explicit overpayment/advance workflow is used.
6. A reversal refers to an allocation event for the same payment/document and does not reverse more than its remaining amount.

Use transaction-safe aggregate checks after acquiring locks; deferred triggers alone are not the serialization mechanism. All event, audit, and idempotency-result writes commit or roll back together.

## Journal correction model

Add a nullable `reversal_of_id` self-reference on `journal_entries`, scoped by composite workspace foreign key, plus a partial unique index allowing at most one full reversal for an original posted entry. A reversal is a new posted journal entry whose debit and credit sides exactly swap the original lines (including currency, account, party, and amount). The original remains posted and immutable; do not change its status to `reversed`. A corrected business result is a separate replacement entry linked through a correction reference and posted in the same transaction as the reversal when the workflow requires replacement.

## Audit and idempotency

The existing audit table is append-only but currently has no reason column. Add a nullable `reason` and a correlation/idempotency reference in a forward-only migration (or store a structured reason in `after_data` if schema compatibility requires it). Financial service transactions must write the event, audit event (`action='reverse'` or the relevant action), and replayable operation result atomically. The authenticated actor comes from server-side request context, never from an untrusted client field.

## Migration and rollout sequence

1. **Expand:** create event table, constraints, indexes, RLS, immutability trigger, and supporting validation functions. Do not alter or drop legacy allocation rows.
2. **Backfill:** copy each legacy allocation as an allocation event; use stable deterministic IDs/keys so reruns are safe. Verify counts and grouped totals.
3. **Dual-read verification:** compare legacy and event-derived net totals for every payment and document. Do not dual-write from clients unless a single database function owns both writes in one transaction.
4. **Switch:** move application reads/writes to event-based allocation services after integration tests pass.
5. **Contract later:** remove the old table/constraint only in a separately reviewed migration after deployed-version compatibility is established.

## Required tests before merge

- Existing allocation rows backfill exactly once and preserve grouped totals.
- Multiple partial allocations for the same payment/document are accepted and summed.
- One payment can allocate across multiple documents; one document can receive multiple payments.
- Payment over-allocation and document over-settlement are rejected.
- Concurrent allocations cannot exceed either payment or document limits.
- Partial and full allocation reversals preserve originals and cannot over-reverse.
- Duplicate client mutation IDs return the original result without duplicate events.
- Reversal and audit writes roll back together on any failure.
- Cross-workspace references and unauthorized actors are rejected by RLS/constraints.
- Journal reversal creates an exactly balanced compensating entry, preserves original lines, and rejects a second reversal.
- Migration is rerunnable/idempotent where applicable and legacy data remains unchanged.

No application code should treat this proposed document as an implemented API contract until migrations and service tests exist.
