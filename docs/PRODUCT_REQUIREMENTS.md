# Product Requirements

## 1. Product scope

Paddy App is a standalone business-management product for paddy traders, farmers' procurement businesses, commission agents, brokers, aggregators, and merchants. It is not part of ELARA.

The initial delivery target is a native Android application using Flutter/Dart, with Kotlin for Android platform integrations. The default UI language is English; Urdu and Sindhi are optional language settings.

## 2. Accounts and workspaces

- Users authenticate with Google Sign-In.
- A user may create or be invited to multiple business workspaces.
- The creator of a new workspace becomes its owner.
- Each workspace has isolated parties, transactions, inventory, files, reports, and members.
- Workspace membership is explicit; one business must never be able to read another business's data.
- Roles planned: Owner, Manager, Accountant, Operator, and Viewer.
- Permissions must be enforced by the backend for every protected operation, not only by hiding app screens.

## 3. Language and usability

- English is the default language.
- Urdu and Sindhi are optional languages.
- Use clear, low-friction forms suitable for users with limited digital literacy.
- Support locally used mixed measurement units and make the selected unit visible on every relevant quantity.

## 4. Business modules

### Dashboard and navigation

Home dashboard, Parties, quick Add Transaction, Inventory, Reports, and Settings.

### Party management

Support farmers, suppliers, customers, brokers/commission agents, paddy traders, rice mills, transporters, and other configurable party types. A party may have more than one relationship/category. Store multiple contact persons and phone numbers, with a primary contact, address, notes, opening balance, and balance direction.

Each party has a dated ledger, receipts, payments, outstanding balance, and shareable statement.

### Purchases

Record supplier, date, one or more paddy varieties/lots, weights and units, gross/tare/net weights, quality measurements, moisture, broken grain, dust/impurities, colour and other defects, rate, amount, configurable quality deductions, bags/bardana, transport/loading expenses, advances, remaining payable, and supporting weighbridge/document images.

One purchase may contain multiple varieties and separate quality lots. Quality deduction rules are configurable by the business and must be visible and reviewable before posting.

### Sales

Record customer, date, one or more lots/varieties, quantities and units, quality, rates, deductions, expenses, receipts, outstanding receivable, and supporting documents. Sales must be linked to inventory lots so stock is reduced accurately.

### Inventory and godowns

Track stock by variety, quality, lot, and godown/location. Support stock receipts, issues, transfers, physical stock counts, shortages, damage, wastage, and adjustments with reasons and audit history. Purchases increase stock and sales decrease stock through linked ledger operations.

### Bardana and weighing

Track bag/bardana types and quantities, bag movements where applicable, weighing records, weighbridge slips, gross/tare/net weights, and unit conversions. Keep original slip images attached to the relevant transaction.

### Payments and accounting

Track cash/bank/payment method, receipts, payments, advances, party balances, expenses, and cashbook. Financial totals must use decimal-safe arithmetic and explicit rounding rules. Posted financial transactions should be reversed/adjusted with a traceable reason rather than silently overwritten.

### Transport and expenses

Record transporter, vehicle/reference details, loading/unloading, freight, other expenses, payer, and the purchase/sale/lot to which each expense belongs.

### Reports

Party statements, purchase/sales registers, stock reports, quality/variety reports, godown reports, cashbook, expense reports, and profitability reports with date filters and export/print options.

## 5. Historical data digitization

Allow importing historical data from:

- Camera photos of paper-register pages
- Scanned PDF documents
- Excel and CSV files
- Opening balances without full transaction history
- Full historical transactions with no fixed year limit

For image/PDF imports, recognition is assistive, not authoritative. Show extracted rows in an editable review screen. The user must verify and confirm before records are posted. Detect likely duplicates, invalid dates, missing units, and arithmetic mismatches. Keep the original source image/document attached to imported records when requested, and record import batch/source metadata.

## 6. Security, privacy, and auditability

- Validate Google ID tokens on the backend.
- Never embed OAuth client secrets in the Android app.
- Enforce workspace isolation and role permissions server-side.
- Use secure transport and protected storage for credentials/tokens.
- Maintain audit events for membership/permission changes, posted/reversed financial transactions, inventory adjustments, and imports.
- Backups and exports must be scoped to the authorized workspace and user permissions.

## 7. Non-goals for the first milestone

- Do not treat the existing browser/PWA ledger prototype as the native Android application.
- Do not add features to the separate ELARA project.
- Do not post AI-extracted records without user confirmation.
- Do not select or hard-code a production backend until its cost, authentication, authorization, backup, and multi-tenant requirements have been assessed.

## 8. Open technical decisions

- Backend framework and hosting approach
- Database and migration strategy
- File/object storage for register scans and transaction documents
- Android OAuth client configuration and signing fingerprints
- Offline-first synchronization and conflict resolution
- Backup/restore and retention policy
