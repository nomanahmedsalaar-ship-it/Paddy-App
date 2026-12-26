# Paddy App — Digital Munshi

Paddy App is an independent product for paddy traders, commission agents, farmers, and rice businesses. Its central idea is simple: **people should be able to run their paddy business with help from a trusted digital munshi**, without needing to understand complicated software.

The product is designed first for local users who currently rely on handwritten registers and may have limited confidence with smartphones or technology.

## Product promise

Keep the familiar business workflow. Make the records easier to create, check, protect, and understand.

- Voice-first interaction in Urdu, Roman Urdu, and English.
- A simple, register-like interface with large, clear actions.
- Familiar paddy units and local trading terminology.
- Transparent records, calculations, and user confirmation before consequential changes.
- Offline-friendly operation for low-connectivity environments.
- Android-first, with Windows, iOS, and Linux planned as later platform targets.

## Core capabilities

- **Digital Munshi assistant:** understand natural spoken instructions, ask for missing details, read back entries, and explain business records in supported languages.
- **Trading ledger:** purchases, sales, suppliers, buyers, customer accounts, payments, advances, credit, and balances.
- **Paddy inventory:** stock by variety, location/godown, and transaction.
- **Quality records:** variety, moisture, broken grain, dirt/foreign matter, colour, and other defects.
- **Weight and local units:** maund, kilogram, bag/bora, and configurable local conversions.
- **Farmer & agriculture workspace:** farms, fields, crop seasons, input use, irrigation, labour, harvest, yield, and season expenses.
- **Business costs and reports:** expenses, transport, handling, daily summaries, outstanding balances, and transparent profit calculations.
- **Data portability:** backup, restore, and clear export/printable records.

## Trust and safety principles

1. Never silently create, alter, settle, or delete a financial transaction. Read it back and obtain confirmation.
2. Show the underlying numbers and calculation breakdown; do not present unexplained AI-generated totals.
3. Keep a visible transaction history and correction/audit trail.
4. Preserve manual-register and paper-diary workflows during onboarding; do not force customers to abandon them.
5. Clearly distinguish confirmed records from drafts, estimates, and AI suggestions.
6. Protect each business's and farmer's data with appropriate access controls and backups.
7. Do not claim a feature is available until it is implemented and tested.

## Android test app

The initial Flutter app is in [`mobile/`](mobile/). It currently provides Trader/Farmer workspace selection, local SQLite purchase and sales registers, an offline party register/khata, payment/receipt workflows, and a stock summary with opening balances and auditable manual adjustments. Confirmed sales atomically add customer receivables; customer receipts and supplier payments atomically update the corresponding party balance. Stock is calculated as opening + purchases - sales + adjustments, with each unit kept separate. Authentication, encrypted local storage, backup/sync, full inventory controls, farmer field/season activity, harvest, crop income, and a recorded-cost net summary are implemented locally; yield-per-acre reporting, comprehensive farm accounting, multi-user access, voice, and AI remain incomplete. The Android CI workflow runs Flutter static analysis and automated tests only; it does not build an APK. APK packaging is reserved for the dedicated release milestone. This is not a production bookkeeping app. See [mobile setup and status](mobile/README.md).

## Documentation

- [Product requirements](docs/PRODUCT_REQUIREMENTS.md)
- [Development roadmap](ROADMAP.md)
- [Farmer & agriculture workflows](docs/FARMER_AGRICULTURE_WORKFLOWS.md)
- [Google sign-in, cloud data & sync architecture](docs/AUTH_CLOUD_DATA_ARCHITECTURE.md)
- [Database architecture](docs/DATABASE_ARCHITECTURE.md)
- [Initial PostgreSQL migration](migrations/0001_core_schema.sql)
- [Trader ledger migration](migrations/0002_trader_ledger.sql)
- [Stock movement migration](migrations/0003_stock_movements.sql)

## Current repository status

The repository has an independent Python package scaffold and PostgreSQL migrations for Google identity records, workspaces, role memberships, configurable units, parties, farms, crop seasons, trader purchase/sale documents, quality assessments, payments, allocations, a double-entry journal with deferred balance checks, and an immutable stock movement ledger with derived on-hand balances. PostgreSQL CI integration tests exercise migration execution, workspace isolation, journal balancing, and allocation limits. This remains database foundation work: Google OAuth login, application APIs, stock transfer/adjustment workflows, voice assistant, sync service, and production bookkeeping UI are not implemented. Migration files are not a deployed database; apply them only through a controlled migration process.

## Development setup

Requires Python 3.11 or newer.

```bash
python -m venv .venv
source .venv/bin/activate
python -m pip install -e ".[dev]"
pytest
```

On Windows PowerShell, activate with `.venv\\Scripts\\Activate.ps1`.

## Development approach

Build with local traders and real farmers. Validate one complete purchase-to-payment-to-ledger journey and one complete field-to-harvest-to-season-summary journey. Prioritize reliability, clarity, and trust over feature count.
