# Implementation Roadmap

## Milestone 0 — Repository and product foundation

- [x] Confirm public repository and main branch.
- [x] Record product direction and core requirements.
- [x] Document implementation roadmap.
- [ ] Agree backend/database architecture.
- [ ] Generate the Flutter Android project with the chosen package ID.
- [ ] Add formatting, static analysis, unit-test, and CI checks.

## Milestone 1 — Google authentication foundation

- [ ] Finish Google Cloud OAuth configuration for Android.
- [ ] Generate and register the debug signing certificate SHA-1.
- [ ] Add the Android OAuth client for the final application ID.
- [ ] Implement Google Sign-In in Flutter.
- [ ] Send the ID token to the backend and validate it server-side.
- [ ] Test sign-in, sign-out, token expiry, and error states.

## Milestone 2 — Backend, users, and business workspaces

- [ ] Select backend, database, hosting, and file storage.
- [ ] Define database migrations and API contracts.
- [ ] Implement user profiles and business workspace creation.
- [ ] Implement invitations, membership, roles, and permission checks.
- [ ] Add automated workspace-isolation and authorization tests.

## Milestone 3 — Parties and opening balances

- [ ] Party categories and multiple relationship types.
- [ ] Multiple contact persons and phone numbers.
- [ ] Party ledger and opening balances.
- [ ] Statement generation and sharing.

## Milestone 4 — Purchase and sales

- [ ] Multi-lot purchase entry.
- [ ] Quality measurements and configurable deductions.
- [ ] Weights, units, bardana, and weighbridge attachments.
- [ ] Sales linked to inventory lots.
- [ ] Receipts, payments, advances, and expenses.
- [ ] Accounting calculation and reversal tests.

## Milestone 5 — Inventory, godowns, and transport

- [ ] Lot-level stock tracking.
- [ ] Variety, quality, and location views.
- [ ] Godown transfers and stock counts.
- [ ] Shortage, damage, and wastage adjustments.
- [ ] Transport and freight allocation.

## Milestone 6 — Historical data import

- [ ] Excel/CSV templates and import preview.
- [ ] Opening-balance import.
- [ ] PDF and camera image upload.
- [ ] Assisted OCR/data extraction with editable review.
- [ ] Duplicate and arithmetic checks.
- [ ] Import audit trail and source-document attachment.

## Milestone 7 — Reports, backup, and release hardening

- [ ] Business reports and exports.
- [ ] Workspace-scoped backup and restore.
- [ ] Offline behavior and sync conflict handling.
- [ ] Security review, performance checks, and accessibility/usability testing.
- [ ] Android release build and installation testing.

## Working rules

- Develop on the repository's `main` branch unless the owner changes this instruction.
- Inspect existing files before replacing them.
- Keep commits focused and tests attached to each feature.
- Never commit secrets, OAuth client secrets, signing keys, or real customer data.
- Mark a milestone complete only when its acceptance checks pass; documentation alone is not implementation.
