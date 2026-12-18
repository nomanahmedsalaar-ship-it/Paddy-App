# Trader purchase and Munshi ledger API contract

**Status:** implementation plan for the next backend slice  
**Base:** existing trader schema in migrations 0001–0002 and authenticated workspace context in Phase 1.

## Goal

Expose a safe, workspace-scoped purchase workflow for a paddy trader. A munshi can create a purchase draft, capture the party, date, paddy variety, quality, weight and rate, review the calculated amount, then confirm it. Confirmation must create the financial journal entry atomically. The client never supplies a user ID or trusted workspace ID.

## API sequence

All routes require the existing bearer session. The active workspace is selected server-side from a validated workspace membership/context; a client-supplied workspace UUID is not authorization.

1. `POST /parties` — create farmer/supplier/buyer/agent party.
2. `GET /parties?query=...` — search parties in the selected workspace.
3. `POST /trades/purchases` — create an idempotent draft purchase.
4. `GET /trades/purchases/{purchase_id}` — retrieve draft/confirmed purchase and its lines.
5. `POST /trades/purchases/{purchase_id}/confirm` — confirm once, atomically post stock/ledger effects.
6. `GET /parties/{party_id}/statement` — read posted party activity and running balance.
7. `POST /payments` and `POST /payments/{payment_id}/confirm` — record payment draft and confirm it against the party's open purchase balance.

## Purchase request

The first implementation supports one or more lines. Each line includes:

- `item_description` (human-readable paddy description)
- `variety` (optional local variety name)
- `quantity` and `unit_id` (workspace-configured units; never assume a universal maund)
- `rate` and `rate_unit_id`
- optional quality fields: moisture %, broken %, foreign matter %, colour notes and defect notes.

Header fields include `party_id`, `occurred_at`, optional `godown_id`, `notes`, and required client-generated `client_mutation_id`. Server derives workspace, creator, currency, document number, line amounts and totals. Decimal arithmetic is used; values are never computed using binary floating point.

## Financial rules

- A purchase draft has no effect on stock, party balance or posted accounts.
- The server validates that party, units, godown and quality references belong to the selected workspace.
- Unit conversion must be explicit and saved as a snapshot on each line; no hidden default conversion.
- Line amount and subtotal are calculated by the server from quantity, rate and rate-unit semantics. Deductions are not silently guessed; they require a visible, separately specified rule and breakdown.
- Confirmation is one database transaction: lock the draft, validate it, mark it confirmed, create balanced journal lines and the corresponding stock movement, and write an audit event.
- A confirmed purchase is immutable. Corrections use a reversal/adjustment flow, never an in-place edit.
- A repeated `client_mutation_id` returns the original result and must not create a duplicate.
- Every query and write uses the authenticated user plus selected workspace and is covered by RLS/isolation tests.

## Munshi usability requirements

- Urdu/Roman Urdu labels and natural local terms can be added in the client without changing the API's stable field names.
- Support PKR and workspace-configured local units.
- Return a clear calculation breakdown: quantity, unit, rate, rate unit, line total, deductions (if any), and payable total.
- Missing required details produce a clear validation response. The assistant may ask for missing values, but may not invent them.
- Confirmation is an explicit user action; AI/voice may prepare a draft but cannot confirm a financial entry without user approval.

## Implementation order

1. Add typed request/response schemas and pure decimal calculation/validation tests.
2. Add workspace-context dependency and party create/search endpoints.
3. Add purchase draft creation and retrieval with idempotency.
4. Add confirmation transaction, journal posting, stock movement and audit event.
5. Add party statement projection and payment workflows.
6. Add PostgreSQL integration tests for RLS, cross-workspace references, idempotency, rollback, balanced journal, and immutable confirmed entries.

## Not in this slice

No APK/debug build, no automatic AI posting, no assumed local-unit conversion, and no production claim until integration tests and client workflows pass.
