# Paddy App — Digital Munshi

Paddy App is an independent product for paddy traders, commission agents, farmers, and rice businesses. Its central idea is simple: **people should be able to run their paddy business by talking to a trusted digital munshi**, without needing to understand complicated software.

The product is designed first for local users who currently rely on handwritten registers and may have limited confidence with smartphones or technology.

## Product promise

Keep the familiar business workflow. Make the records easier to create, check, protect, and understand.

- Voice-first interaction in Sindhi, Urdu, and Roman Urdu.
- A simple, register-like interface with large, clear actions.
- Familiar paddy units and local trading terminology.
- Transparent records, calculations, and user confirmation before consequential changes.
- Offline-friendly operation for low-connectivity environments.
- Web, Android, and iOS experience over the product roadmap.

## Core capabilities

- **Digital Munshi assistant:** understand natural spoken instructions, ask for missing details, read back entries, and explain business records in the user's language.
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

## Documentation

- [Product requirements](docs/PRODUCT_REQUIREMENTS.md)
- [Development roadmap](ROADMAP.md)
- [Farmer & agriculture workflows](docs/FARMER_AGRICULTURE_WORKFLOWS.md)
- [Google sign-in, cloud data & sync architecture](docs/AUTH_CLOUD_DATA_ARCHITECTURE.md)

## Current repository status

The repository now has an independent Python package scaffold under `src/paddy_app/`, basic project configuration, and a starter test. The previous unrelated `src/hermes/` prototype and its tests have been removed. Paddy App's actual trading, farmer, authentication, database, and user-interface features are **not implemented yet**. Documentation describes intended behavior, not shipped functionality.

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
