# Domain Model Draft (Architecture-Agnostic)

**Status:** Draft for engineering review — not an approved database schema.  
**Purpose:** Define the business concepts and integrity rules before choosing a backend or database.  
**Constraint:** This document must not be treated as permission to select a paid service or finalize a database technology.

## 1. Design principles

- Every business record belongs to exactly one business workspace unless it is explicitly a global reference value.
- A user can belong to multiple workspaces. Membership and role are scoped to a workspace.
- The backend must derive and verify the caller's workspace access. Never trust a client-supplied `workspace_id` by itself.
- Use stable identifiers (UUIDs or an equivalent database-generated identifier).
- Store timestamps in UTC and retain the business transaction's local date separately where needed.
- Store money and quantities using exact decimal representations or integer-scaled values. Never use binary floating point for posted financial totals.
- Posted financial and stock records are immutable in business meaning: corrections create linked reversals or adjustments with reasons.
- Keep original source documents and audit metadata linked to the records they support.

## 2. Identity and workspace concepts

### User
Represents a person authenticated through Google Sign-In.

Suggested fields:
- `id`
- `google_subject` (unique, verified by the backend)
- `display_name`
- `email`
- `created_at`, `updated_at`

Do not use email as the permanent identity key; email addresses can change.

### Workspace
Represents one independently managed business.

Suggested fields:
- `id`
- `name`
- `business_type` (configurable or extensible)
- `base_currency`
- `timezone`
- `created_by_user_id`
- `created_at`, `updated_at`

### Workspace membership
Joins a user to a workspace.

Suggested fields:
- `id`
- `workspace_id`
- `user_id`
- `role` (Owner, Manager, Accountant, Operator, Viewer)
- `status` (invited, active, suspended, removed)
- `invited_by_user_id`
- `created_at`, `updated_at`

Integrity rules:
- Unique active membership per `workspace_id + user_id`.
- Every workspace must always have an active Owner.
- Role changes, invitations, removals, and suspensions must create audit events.
- A user must not gain access merely by knowing a workspace ID.

## 3. Parties and contacts

### Party
A business counterparty such as a farmer, supplier, customer, broker, rice mill, transporter, or other contact.

Suggested fields:
- `id`, `workspace_id`
- `display_name`
- `notes`
- `address`
- `status`
- `created_at`, `updated_at`

Party categories should be modeled as many-to-many relationships (or an equivalent extensible structure), because one party may act in multiple roles.

### Party contact
Stores multiple contact persons and phone numbers for a party.

Suggested fields:
- `id`, `workspace_id`, `party_id`
- `contact_name`, `phone`, `label`
- `is_primary`

### Party ledger account
Represents the party's balance within a workspace. Opening balances need an explicit effective date, amount, currency, and whether the party is payable or receivable. Opening balances must be represented in the ledger/audit trail, not silently injected into a displayed balance.

## 4. Trading and inventory concepts

### Variety
A workspace-configurable paddy variety or grade label. Avoid a hard-coded list that cannot represent local names and aliases.

### Unit of measure
A workspace-configurable unit (for example kg, maund, ton, bag) with a documented conversion relationship where conversion is valid. Do not assume every local unit has one universal conversion value; allow workspace-specific definitions and preserve the original entered quantity and unit.

### Purchase / purchase line
A purchase header identifies the supplier, date, reference, status, and totals. Each line represents a separately measurable variety/quality lot with its own quantity, unit, rate, deductions, and amount.

### Sale / sale line
A sale header identifies the customer, date, reference, status, and totals. Each line must identify the inventory lot(s) consumed, quantity and unit, quality/rate details, deductions, and amount. A sale must not silently create negative stock.

### Inventory lot
Tracks received stock by workspace, variety, quality attributes, source transaction, and current godown/location. Stock changes should be represented by stock movements, not by directly overwriting a quantity field.

### Stock movement
An append-only record for receipt, issue, transfer, count adjustment, shortage, damage, or wastage. Transfers should be represented as linked outgoing and incoming movements (or an equivalent atomic transfer) so the source and destination reconcile.

### Godown / location
A workspace-owned storage location. A lot may be split across locations through recorded movements; do not duplicate the same stock balance across godowns.

### Quality observation
Stores measured or assessed values such as moisture, broken grain, dust/impurities, colour, and other defects. Keep raw observed values separate from any calculated commercial deduction.

### Bardana and weighing
Represent bag types, bag quantities, weighing events, gross/tare/net values, units, and attached weighbridge slips. Preserve the entered values and the unit used at the time of weighing.

## 5. Money, payments, and expenses

### Financial transaction
A posted financial event such as purchase payable, sale receivable, receipt, payment, advance, expense, reversal, or adjustment.

### Payment allocation
Links a receipt/payment to one or more outstanding transactions. The system must support partial payments and prevent allocating more than the available unapplied amount unless an explicitly modeled credit/advance is intended.

### Expense
Stores category, amount, currency, payer, date, optional transporter/vehicle details, and links to the relevant purchase, sale, lot, or workspace overhead.

### Cash/bank account
A workspace-owned cash or bank ledger account. Transfers between accounts must be recorded as paired, auditable movements.

Integrity rules:
- Every posted amount has a currency and defined rounding policy.
- Store the original rate, quantity, deductions, and calculated amount used when posting.
- Recalculate previews freely, but preserve the posted calculation snapshot.
- Reversal records must reference the original transaction and explain the reason.
- Party balances and cashbook balances must be derivable from posted ledger events; cached totals are never the sole source of truth.

## 6. Documents and historical imports

### Attachment
Stores metadata for a document/image in protected object storage: workspace, owner, storage key, media type, size, checksum, upload time, and access scope. Do not expose public permanent URLs for private business documents.

### Import batch
Tracks source type (photo, PDF, spreadsheet, CSV), uploader, upload time, processing status, and review/confirmation status.

### Import row
Stores extracted or parsed candidate data, validation messages, duplicate warnings, and the final linked record after an authorized user confirms it. OCR output is untrusted input until reviewed.

## 7. Audit and synchronization

### Audit event
Records actor, workspace, action, entity type/id, timestamp, reason, and a minimal before/after change representation where appropriate. Never log credentials, tokens, or unnecessary sensitive document contents.

### Sync metadata
If offline-first behavior is implemented, each mutable draft needs a stable client-generated ID, version/revision, and sync state. Conflict resolution must be defined per record type. Posted financial and stock events must not use last-write-wins to silently overwrite one another.

## 8. Relationship overview

- User many-to-many Workspace through Workspace Membership.
- Workspace owns Parties, varieties, units, godowns, accounts, transactions, inventory lots, attachments, and audit events.
- Party has many Party Contacts and Party Ledger events.
- Purchase has many Purchase Lines; a posted purchase line can create one or more Inventory Lots and stock receipts.
- Sale has many Sale Lines; each sale line consumes one or more Inventory Lots through stock issues.
- Financial transactions can be allocated to multiple outstanding purchase/sale/expense obligations through Payment Allocations.
- Inventory Lots have many Stock Movements and may move between Godowns.
- Import Batch has many Import Rows; confirmed rows link to created business records.

## 9. Decisions still open

These require a documented comparison and owner approval before implementation is locked:

1. Backend framework and hosting.
2. Relational database and migration tooling.
3. Private file/object storage and backup strategy.
4. Offline-first scope and conflict-resolution policy.
5. Exact local unit catalogue, conversion rules, and rounding policy.
6. Accounting posting model and whether formal double-entry bookkeeping is required in the first release.
7. Data retention, export, restore, and deletion policy.

## 10. Review checklist before schema implementation

- [ ] Confirm business terms and workflows with the owner.
- [ ] Agree exact unit conversion and rounding rules.
- [ ] Define posting and reversal behavior for purchases, sales, payments, and stock.
- [ ] Define role-permission matrix for every entity and operation.
- [ ] Define workspace-isolation tests for every API/data access path.
- [ ] Select backend/database only after cost and trade-off comparison.
- [ ] Convert this draft into versioned migrations and API contracts.
