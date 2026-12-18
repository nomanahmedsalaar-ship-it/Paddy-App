# Database Architecture — Paddy App (Digital Munshi)

**Status:** Design specification; not implemented  
**Version:** 1.1  
**Date:** 2026-12-18  
**Audience:** Product, engineering, security, and data stakeholders

This document extends the product, farmer-workflow, and authentication/cloud-data specifications. It defines a relational data model for farmer and trader workspaces, financial integrity, local units, inventory, offline synchronization, and tenant isolation. It does not select an ORM or claim that any feature is implemented.

## 1. Design principles

1. **Identity is not tenancy.** A person signs in once but may belong to multiple workspaces. A workspace owns its records.
2. **Workspace isolation is enforced server-side and, where supported, in the database.** Hiding records in the UI is not authorization.
3. **Financial truth is ledger-based.** Confirmed financial events are auditable and corrected by reversal/adjustment, not silent overwrites.
4. **Units are explicit and configurable.** Never assume a universal maund, bag/bora, or land-area conversion.
5. **Offline retries are idempotent.** Replaying one device operation must not create a second payment, purchase, or harvest record.
6. **AI does not calculate or commit financial facts.** Application code performs arithmetic; users confirm consequential drafts.
7. **Minimize personal data.** Store only what the product needs and support authorized export and erasure workflows.

## 2. Identity and authentication

### 2.1 User identity

Google OAuth 2.0 / OpenID Connect is the initial sign-in provider. The backend validates the ID token (signature, issuer, audience, expiry, and verified-email claim) and identifies the user by Google's stable subject identifier, not by email alone.

Never store Google passwords. OAuth client secrets and service credentials belong in a server-side secret manager or protected deployment environment, never in the database as ordinary application data, client bundles, or source control. Paddy App operational records live in its own database; Gmail is an identity provider, not the ledger database.

### 2.2 Core identity tables

**users**

| Column | Type | Notes |
|---|---|---|
| id | UUID PK | Internal stable identifier |
| created_at, updated_at | TIMESTAMPTZ | |
| display_name | TEXT | Optional display name |
| preferred_locale | TEXT | e.g. sd, ur, en |
| status | TEXT/ENUM | active, disabled, deletion_pending |
| last_login_at | TIMESTAMPTZ | Optional |

**auth_identities**

| Column | Type | Notes |
|---|---|---|
| id | UUID PK | |
| user_id | UUID FK → users | |
| provider | TEXT | Initially google |
| provider_subject | TEXT | Stable provider subject |
| email | CITEXT/TEXT | Verified email snapshot; mutable |
| email_verified | BOOLEAN | |
| created_at | TIMESTAMPTZ | |
| UNIQUE(provider, provider_subject) | | One provider identity maps to one app user |

Do not make email the permanent identity key. Do not automatically merge accounts because their email strings match. Account linking and recovery require a separate verified flow. Store only the profile claims needed by the product.

## 3. Workspaces, tenancy, and membership

The existing product architecture calls the customer boundary a **workspace**. In this document, workspace_id is the tenant boundary. A workspace can be farmer, trader, or mixed; a person can belong to several workspaces.

**workspaces**

| Column | Type | Notes |
|---|---|---|
| id | UUID PK | |
| name | TEXT NOT NULL | |
| workspace_type | TEXT/ENUM | farmer, trader, mixed |
| owner_user_id | UUID FK → users | |
| timezone | TEXT | Explicit local timezone |
| default_currency | CHAR(3) | Usually PKR for initial market |
| settings | JSONB | Non-secret workspace configuration |
| created_at, updated_at | TIMESTAMPTZ | |
| deleted_at | TIMESTAMPTZ NULL | Soft deletion |

**workspace_members**

| Column | Type | Notes |
|---|---|---|
| id | UUID PK | |
| workspace_id | UUID FK → workspaces | |
| user_id | UUID FK → users | |
| role | TEXT/ENUM | owner, manager, accountant, munshi, staff, viewer, farmer_collaborator |
| status | TEXT/ENUM | invited, active, suspended, removed |
| permissions | JSONB NULL | Optional narrowly scoped overrides |
| invited_by | UUID FK → users NULL | |
| joined_at | TIMESTAMPTZ NULL | |
| UNIQUE(workspace_id, user_id) | | |

Roles are defaults, not a substitute for action-level authorization. Owner-only actions include ownership transfer and workspace deletion. A viewer is read-only. A munshi/staff member receives only the operational permissions explicitly granted by the owner.

### 3.1 Tenant-isolation rules

- Every workspace-owned table has workspace_id NOT NULL.
- Every query, background job, report, search, export, backup request, and sync operation is authorized against the active workspace membership and requested action.
- Use composite uniqueness and foreign keys such as UNIQUE(workspace_id, id) on parent tables and composite references (workspace_id, parent_id) from child tables. This prevents a row in workspace A from referencing a parent row in workspace B.
- PostgreSQL deployments must enable and force row-level security (RLS) on every workspace-scoped table, with policies for both reads and writes. Set app.current_workspace_id transaction-locally for every request/transaction using a trusted backend value derived from authenticated membership; never trust a client-supplied workspace ID by itself.
- Use a restricted application DB role that does not own protected tables and cannot bypass RLS. Background/system jobs use separately controlled roles and audited, narrowly scoped access.
- Missing workspace context must deny access, not fall back to unrestricted access.
- Integration tests must prove that a user in workspace A cannot read, insert, update, delete, search, export, or sync workspace B records, including by guessing UUIDs and through nested relationships.

## 4. Common data conventions

- Primary keys: UUIDs generated by the server or a collision-resistant client UUID where offline creation is required.
- Timestamps: UTC TIMESTAMPTZ; retain the workspace timezone for display and local date interpretation.
- Money: exact NUMERIC(precision, scale) with explicit currency; never floating-point.
- Quantities and rates: exact NUMERIC; always retain their unit.
- Financial state: draft, confirmed, reversed/cancelled as appropriate. Drafts do not affect confirmed balances or stock.
- Concurrency: row_version integer (or equivalent optimistic concurrency token) on mutable master/draft rows.
- Traceability: created_at, created_by, updated_at, updated_by where applicable.
- Deletion: soft-delete master data where appropriate; do not erase confirmed financial history by cascading deletes.

All workspace-owned tables should have a composite key/unique constraint strategy that makes cross-workspace foreign-key references impossible, not merely unlikely.

## 5. Units, conversions, and currencies

**unit_definitions**

| Column | Type | Notes |
|---|---|---|
| id | UUID PK | |
| workspace_id | UUID NULL | NULL only for immutable system defaults; workspace overrides are scoped |
| code | TEXT | e.g. kg, maund, bora, bag, acre |
| display_name | TEXT | Local display label |
| dimension | TEXT | mass, area, volume, count, time, etc. |
| base_unit_code | TEXT | Base unit within the same dimension |
| is_active | BOOLEAN | |
| UNIQUE(workspace_id, code) | | Enforce system-default/override uniqueness appropriately |

**unit_conversions**

| Column | Type | Notes |
|---|---|---|
| id | UUID PK | |
| workspace_id | UUID NOT NULL | |
| from_unit_id, to_unit_id | UUID | Both scoped to same workspace or approved system defaults |
| factor | NUMERIC(24,10) | Positive exact multiplier |
| effective_from, effective_to | TIMESTAMPTZ/DATE | Versioned validity |
| created_by | UUID FK → users | |
| UNIQUE(workspace_id, from_unit_id, to_unit_id, effective_from) | | |

Conversion rules:
- Never assume all local maunds or bags have the same weight. The workspace owner configures the value used by that business.
- Reject conversions across incompatible dimensions.
- A transaction line stores the entered quantity/unit and a conversion-factor snapshot (and normalized quantity/unit when conversion is applicable). Later changes to a unit definition must not rewrite historical calculations.
- Area units (acre/hectare) and weight units (kg/maund) are distinct dimensions.
- Currency is explicit on every monetary event. Currency conversion, if ever supported, needs a dated exchange-rate source and snapshot; never silently mix currencies.

## 6. Parties and contacts

**parties** is the workspace-scoped counterparty record for a farmer, supplier, buyer, commission agent, customer, or a person serving more than one role.

| Column | Type | Notes |
|---|---|---|
| id | UUID PK | |
| workspace_id | UUID NOT NULL | |
| party_type | TEXT/ENUM | farmer, supplier, buyer, agent, customer, other |
| display_name | TEXT NOT NULL | |
| phone | TEXT NULL | Store only if needed |
| address_text | TEXT NULL | Optional |
| linked_user_id | UUID FK → users NULL | Only with explicit linking/permission |
| notes | TEXT NULL | Minimize sensitive free text |
| created_at, updated_at, deleted_at | TIMESTAMPTZ | |

Indexes: (workspace_id, display_name), (workspace_id, phone) where phone is collected. A linked app user does not gain access to the workspace merely because a party row references them.

## 7. Farmer and agriculture domain

**farms**
- id, workspace_id, farmer_party_id, name, location_text, optional coordinates, timestamps.
- Composite FK (workspace_id, farmer_party_id) → parties(workspace_id, id).

**fields**
- id, workspace_id, farm_id, name, area_value NUMERIC, area_unit_id, tenure_type (owned, rented, shared, other), timestamps.
- Area unit must have dimension area. Historical crop records remain linked when field details change.

**crop_seasons**
- id, workspace_id, field_id, crop_name, variety, season_label, planted_on, expected_harvest_on, harvested_on, status, timestamps.
- Estimates and actual dates/quantities are separate; unknown values remain NULL rather than guessed.

**agriculture_records**
- id, workspace_id, crop_season_id, record_type (land_preparation, seed, sowing, irrigation, fertilizer, spray, weeding, labour, machinery, fuel, harvest, expense, note), occurred_at, description, optional quantity, unit_id, amount, currency, created_by, status, client_mutation_id.
- Use separate cost/input lines where one activity has multiple expenses or inputs. Do not mix advisory suggestions with confirmed farm records.

**harvest_lots** (recommended explicit entity)
- id, workspace_id, crop_season_id, harvested_at, quantity, unit_id, optional quality reference, storage location, status.
- Harvested quantity is not automatically sold quantity. Sales and stock movements reference the harvest lot through traceable links, with farmer permission for external sharing.

## 8. Paddy trading, quality, and inventory

### 8.1 Godowns and stock

**godowns:** id, workspace_id, name, location_text, timestamps.

**inventory_lots:** id, workspace_id, godown_id, variety, optional quality snapshot, created_at, status. Lot identity is stable; current stock is derived from movements, not maintained as the only source of truth.

**stock_movements**

| Column | Type | Notes |
|---|---|---|
| id | UUID PK | |
| workspace_id | UUID NOT NULL | |
| inventory_lot_id | UUID FK | Same workspace |
| movement_type | TEXT/ENUM | receipt, issue, transfer_out, transfer_in, adjustment, return |
| quantity | NUMERIC | Positive quantity; direction is encoded by type |
| unit_id | UUID FK | |
| occurred_at | TIMESTAMPTZ | |
| source_type, source_id | TEXT, UUID | Purchase, sale, transfer, adjustment, etc. |
| transfer_group_id | UUID NULL | Pairs transfer-out and transfer-in |
| status | TEXT/ENUM | draft, confirmed, reversed |
| client_mutation_id | UUID | Idempotency key |
| created_by | UUID FK → users | |

A transfer must create balanced out/in movements in one database transaction. Stock corrections are explicit adjustments with reason and audit event. Prevent negative stock unless the workspace explicitly enables it and the event is clearly flagged.

### 8.2 Purchases and sales

Use a shared trade_transactions header with transaction_type (purchase, sale, purchase_return, sale_return, stock_adjustment where appropriate) and normalized trade_transaction_lines. Separate purchase/sale tables are also acceptable if the same integrity rules are maintained.

**trade_transactions** header fields:
- id, workspace_id, transaction_type, party_id, occurred_at, status (draft, confirmed, reversed), currency, reference_number, notes, created_by, confirmed_by, confirmed_at, row_version, client_mutation_id.

**trade_transaction_lines**:
- id, workspace_id, transaction_id, line_number, variety, quantity, unit_id, conversion_snapshot, normalized_quantity, normalized_unit_id, rate, rate_unit_id, gross_amount, deduction_amount, net_amount, optional quality_record_id.

Store line-level amounts and the exact calculation inputs used. Server-side application code recalculates totals using decimal arithmetic and validates that submitted totals match; do not trust an AI-produced total or client-submitted amount. Confirming a transaction, creating its stock movement, and posting its journal entries must be atomic.

### 8.3 Quality records

**quality_records:** id, workspace_id, variety, moisture_pct, broken_pct, foreign_matter_pct, colour_notes, structured other_defects, assessed_at, assessed_by, source/measurement notes.

Quality measurements attach to the relevant transaction line or lot through workspace-scoped foreign keys. Deductions are transparent, configured rules with a version/snapshot on the transaction; never silently apply an undisclosed deduction.

## 9. Financial accounting, payments, and balances

A single signed amount on an account row is not enough for a robust multi-party ledger. Use journal headers and balanced journal lines (double-entry structure), while presenting familiar party statements to users.

**accounts**
- id, workspace_id, optional party_id, account_code, account_type (cash, bank, receivable, payable, advance, income, expense, inventory, equity), currency, is_active.
- Composite FK to party when present.

**journal_entries**
- id, workspace_id, entry_date, description, source_type, source_id, status (draft, posted, reversed), created_by, posted_by, posted_at, client_mutation_id.
- A posted journal entry is immutable. Corrections use a reversal and a replacement entry.

**journal_lines**
- id, workspace_id, journal_entry_id, account_id, optional party_id, debit, credit, currency, description.
- Each posted journal entry must balance: total debit equals total credit per currency. Enforce through a transaction-safe posting service and database constraints/triggers where feasible; ordinary row CHECK constraints alone cannot validate a sum across lines.

**payments**
- id, workspace_id, party_id, amount, currency, method (cash, bank, mobile_wallet, other), paid_at, reference, status, created_by, confirmed_by, confirmed_at, client_mutation_id.

**payment_allocations**
- id, workspace_id, payment_id, target_transaction_id or target account, allocated_amount, currency.
- Allows one payment to settle multiple invoices or one invoice to receive multiple payments. Unallocated amount remains visible as party credit/advance.

**expenses**
- id, workspace_id, category, description, amount, currency, occurred_at, optional party/field/crop reference, status, client_mutation_id.

Outstanding balances are derived from posted journal lines and allocations, not a manually edited balance field. Opening balances must be introduced through an explicit, auditable opening journal entry. A party statement is a projection of posted entries with running balance and clear debit/credit labels. Never silently net different currencies.

## 10. Offline-first synchronization and idempotency

**devices**
- id (UUID), user_id, optional device label, created/last_seen/revoked timestamps. A device is bound to an authenticated user; it is not itself authorization.

**sync_operations**
- id, workspace_id, user_id, device_id, client_operation_id (UUID), operation_type, entity_type, entity_id, payload or payload reference, status (pending, accepted, rejected, conflict), server_version, timestamps, error code.
- Unique constraint (workspace_id, device_id, client_operation_id); server must return the prior result when the same operation is retried.

Rules:
- Each offline create/update has a client-generated operation UUID. Server validates membership, permissions, references, units, and arithmetic before accepting it.
- Draft/master-data updates use optimistic concurrency (row_version); conflicts are returned to the client for explicit resolution.
- Posted financial events are immutable. Correct them through reversals/adjustments; never last-write-wins merge payments or confirmed sales.
- Pull changes through a workspace-scoped cursor/change feed. Cursor advancement and operation acknowledgement must be transaction-safe.
- Pending local records are visibly distinct from server-confirmed records. Failed/rejected sync must preserve the local draft and explain the next action.
- A possible duplicate detected by similar party/amount/date is a warning for human review, not an automatic block; legitimate repeated transactions occur.

## 11. Audit, privacy, backup, and deletion

**audit_events** (append-only):
- id, workspace_id, actor_user_id, entity_type, entity_id, action, before_data, after_data, occurred_at, optional request/correlation ID.
- Record create, update, confirm, reverse, permission change, member removal, export, and deletion events. Avoid logging secrets, OAuth tokens, or unnecessary PII.
- Financial posting/reversal and permission changes must create audit events in the same transaction as the change.

Privacy and lifecycle:
- Collect only necessary personal data; define retention periods and document why each category is stored.
- Provide workspace-scoped export after verifying owner/authorized role.
- Support account and workspace erasure requests with identity verification, authorization checks, retention/legal-hold review, and an auditable completion record.
- Erasure must not let one tenant delete another tenant's data. Where legal/accounting retention applies, restrict access and retain only what is required; explain limitations to the requester.
- On member removal, revoke active sessions/workspace access and device sync authorization promptly.
- Backups require encryption, access controls, defined retention, point-in-time recovery where supported, and tested restore drills. A successful backup job alone is not proof of recoverability.

## 12. Indexes and operational constraints

Minimum indexes (adapt after query-plan measurement):
- auth_identities(provider, provider_subject) UNIQUE.
- workspace_members(workspace_id, user_id) UNIQUE and (user_id, status).
- Workspace-scoped party names/phones: (workspace_id, display_name), (workspace_id, phone).
- Transactions: (workspace_id, occurred_at), (workspace_id, party_id, occurred_at), unique operation-key constraint.
- Journal lines: (workspace_id, account_id, journal_entry_id) and (workspace_id, party_id).
- Stock movements: (workspace_id, inventory_lot_id, occurred_at).
- Agriculture records: (workspace_id, crop_season_id, occurred_at).
- Audit: (workspace_id, occurred_at), (workspace_id, entity_type, entity_id).
- Sync operations: unique (workspace_id, device_id, client_operation_id) and (workspace_id, status, created_at).

Use versioned migrations. Production schema changes should use expand/contract steps for breaking changes. Backfills must be idempotent, observable, and auditable. Test migrations against representative data and verify rollback/recovery strategy before release.

## 13. Integration and acceptance tests

The following are release-blocking tests, not optional documentation checks:

### Identity
- Valid Google tokens resolve consistently to the same user via provider subject.
- Invalid signature, issuer, audience, expiry, or unverified email are rejected according to policy.
- Matching email alone never silently merges two provider identities.

### Workspace isolation and permissions
- User A cannot read, insert, update, delete, search, report on, export, or sync workspace B rows.
- Cross-workspace foreign-key references are rejected by the database.
- Missing or invalid RLS workspace context returns no data and rejects writes.
- Staff cannot perform owner-only operations.
- Member removal revokes access to APIs, exports, and sync.

### Financial and inventory integrity
- Posted journal entries balance per currency.
- Draft entries do not affect balances or stock.
- Payment allocations never exceed the payment or target open amount unless an explicit credit/overpayment workflow allows it.
- Reversal preserves the original record and produces an auditable correcting entry.
- Confirming purchase/sale, stock movements, and journal posting is atomic.
- Unit conversion uses the saved snapshot and historical totals do not change when a workspace edits its conversion settings.

### Offline and recovery
- Replaying an identical operation ID does not create duplicate records.
- Two devices editing one draft produce a visible version conflict.
- A confirmed financial event is never silently overwritten by sync.
- Backup restore reproduces business records, journal history, and audit events in a separate environment.

## 14. Out of scope

- Selecting a specific managed database vendor or ORM.
- Application-layer agent/assistant frameworks.
- UI design for conflict-resolution screens.
- Exact HTTP/API contracts (to be specified separately).
- Production legal/tax policy for every jurisdiction; validate with qualified local professionals before launch.

## 15. Entity relationship overview

The following is a logical overview; implementation may split or combine tables while preserving the integrity and isolation rules above.

\`\`\`mermaid
erDiagram
    USERS ||--o{ AUTH_IDENTITIES : signs_in_with
    USERS ||--o{ WORKSPACE_MEMBERS : joins
    WORKSPACES ||--o{ WORKSPACE_MEMBERS : contains
    WORKSPACES ||--o{ PARTIES : owns
    WORKSPACES ||--o{ FARMS : owns
    PARTIES ||--o{ FARMS : farmer
    FARMS ||--o{ FIELDS : contains
    FIELDS ||--o{ CROP_SEASONS : grows
    CROP_SEASONS ||--o{ AGRICULTURE_RECORDS : logs
    CROP_SEASONS ||--o{ HARVEST_LOTS : produces
    WORKSPACES ||--o{ TRADE_TRANSACTIONS : records
    PARTIES ||--o{ TRADE_TRANSACTIONS : counterparty
    TRADE_TRANSACTIONS ||--o{ TRADE_TRANSACTION_LINES : contains
    WORKSPACES ||--o{ GODOWNS : owns
    GODOWNS ||--o{ INVENTORY_LOTS : stores
    INVENTORY_LOTS ||--o{ STOCK_MOVEMENTS : moves
    WORKSPACES ||--o{ JOURNAL_ENTRIES : posts
    JOURNAL_ENTRIES ||--|{ JOURNAL_LINES : contains
    ACCOUNTS ||--o{ JOURNAL_LINES : classifies
    PARTIES ||--o{ PAYMENTS : pays_or_receives
    PAYMENTS ||--o{ PAYMENT_ALLOCATIONS : allocates
    USERS ||--o{ AUDIT_EVENTS : acts
    WORKSPACES ||--o{ AUDIT_EVENTS : scopes
    DEVICES ||--o{ SYNC_OPERATIONS : submits
    WORKSPACES ||--o{ SYNC_OPERATIONS : scopes
\`\`\`

## 16. Revision history

| Version | Date | Notes |
|---|---|---|
| 1.0 | 2026-12-18 | Initial production-oriented draft |
| 1.1 | 2026-12-18 | Aligned workspace terminology with existing architecture; strengthened composite tenant references and PostgreSQL RLS; added balanced journal model, payment allocation, harvest lots, versioned unit conversions, and sync idempotency tests |
| 1.2 | 2026-12-18 | Implemented migration 0004 for user-bound devices, idempotent offline operation keys, workspace-scoped sync operations, and append-only audit events with RLS |


## 17. Implemented audit and offline-sync schema (migration 0004)

Migration `0004_audit_and_sync.sql` implements the first database layer for offline operation replay and audit history:

- `devices` binds each registered device to one app user. Revoked devices remain identifiable for audit and sync rejection.
- `sync_operations` stores the submitting user/device, client-generated operation UUID, operation type, entity reference, JSON payload/result, processing state, and timestamps.
- A unique constraint on `(workspace_id, device_id, client_operation_id)` makes a repeated client operation identifiable and prevents a second row from being created.
- Sync rows are visible only to the authenticated user in the transaction-selected workspace, with active membership and device ownership checked by database constraints/policies.
- `audit_events` stores actor, workspace, entity, action, optional before/after JSON, request ID, and event time.
- Audit events allow member-scoped reads and authenticated inserts only. A database trigger rejects update/delete so corrections are represented by new events.

The migration does not yet implement the sync HTTP API, conflict-resolution workflow, device enrollment/revocation endpoints, or the service layer that validates Google identity and workspace permissions. Those must be completed and tested before production use. The client must not be trusted to choose its own authenticated user or workspace context.


## 18. Sync integrity hardening (migration 0005)

Migration `0005_sync_integrity.sql` adds database-enforced safeguards around offline devices and operation history:

- Device ownership and identity cannot be changed after registration.
- Once revoked, a device cannot be reactivated by updating its row.
- Revoked devices cannot read or submit sync operations under the workspace RLS policy.
- A sync operation's client identity, entity, and submitted payload are immutable.
- Pending operations may transition only to a terminal accepted, rejected, or conflict state.
- Processed operations cannot be edited or deleted.

These are database safeguards, not a complete sync service. The backend still needs to authenticate each request, verify active device/session state, return the original result for idempotent retries, validate operation payloads and role permissions, and record audit events in the same transaction as each accepted financial change.
