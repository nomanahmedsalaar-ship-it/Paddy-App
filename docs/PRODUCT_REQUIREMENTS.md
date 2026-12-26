# Product Requirements — Paddy App

## 1. Target users and environment

Primary users are local paddy traders, commission agents, farmers, agricultural input dealers, and rice-business operators who commonly maintain handwritten registers. Many have limited familiarity with apps and may distrust digital systems. Design for affordable smartphones, intermittent connectivity, local languages, and real market practices.

## 2. Product identity

**Paddy App is a Digital Munshi and farm-business companion, not a complicated accounting package.** Traders should be able to speak naturally to it as they would speak to a trusted clerk. Farmers should be able to ask it about their farm records and daily work in familiar language. A conventional visual register remains available at all times.

## 3. Interaction requirements

- Voice-first, but never voice-only: all important tasks must have a clear manual path.
- Languages: Urdu, Roman Urdu, and English, with language adaptation based on the user's speech.
- Use short prompts, familiar words, large touch targets, and clear numeric displays.
- The assistant asks one clear follow-up when required information is missing.
- The assistant reads back proposed transactions, units, rates, totals, deductions, and balances before saving.
- Explicit confirmation is required before creating or changing financial records; deletion and settlement require especially clear confirmation.
- The assistant must say when it did not understand rather than guessing.

## 4. Paddy trading ledger

- Parties: suppliers, buyers, farmers, commission agents, and customers.
- Transactions: purchases, sales, returns/adjustments where supported, payments, advances, expenses, and credit.
- Each party has a chronological ledger, opening balance, debit/credit movement, and closing/outstanding balance.
- Each transaction stores date, party, commodity/variety, quantity, unit, rate, gross amount, deductions, net amount, payment state, and notes as applicable.
- Calculations must be deterministic and independently testable. AI may interpret instructions but must not be the source of truth for arithmetic.

## 5. Paddy-specific data

Capture variety, moisture, broken grain, dirt/foreign matter, colour, and other agreed quality defects. Support configurable quality deductions and show every deduction in the settlement breakdown. Support maund, kilogram, bag/bora, and business-configured conversions; never assume a universal local conversion without configuration.

## 6. Farmer and agriculture management system

Paddy App must include a dedicated **Farmer & Agriculture** workspace, not just a trader ledger. It should be simple enough for farmers who currently keep notes in paper diaries or rely on memory.

### Farmer profile and land
- Farmer/family contact profile and farm/field records.
- Land area with locally used units (configurable, e.g. acre and hectare).
- Field name/location, ownership or tenancy status, and crop history.
- Multiple farms/fields under one farmer.

### Crop and season planning
- Crop, variety, season, sowing/transplanting date, expected harvest, and field-wise crop diary.
- Activity reminders for land preparation, seed, sowing, irrigation, fertilizer, pesticide, and harvest.
- Record actual activities and quantities used, not just reminders.

### Inputs, irrigation, and costs
- Seed, fertilizer, spray/pesticide, fuel, labour, machinery, water/irrigation, rent, and transport records.
- Supplier, purchase date, quantity, unit, price, credit/payment status, and field/crop allocation.
- Irrigation date, method, duration/turn, and cost where relevant.
- Input inventory and usage by field, with warnings for low stock where configured.

### Harvest, yield, and sales
- Harvest date, field, harvested quantity, quality/grade, storage, and sale details.
- Yield per local land unit and crop/field/season comparisons.
- Link farmer harvest lots to a paddy trader or mill purchase only with the farmer's permission and a traceable record.

### Farmer accounts and reports
- Farmer income, expenses, input credit, loans/advances, payments, and outstanding balances.
- Field-wise and season-wise cost, yield, revenue, and gross margin, with transparent calculations.
- Printable/shareable summaries that can be checked against paper records.

### Agricultural guidance boundaries
- The assistant may explain general farming information and organize a farmer's own records.
- Localized recommendations must account for crop, season, location, and conditions, and must clearly show uncertainty.
- Do not invent weather, soil test, pest diagnosis, or market price data.
- For pesticide/fertilizer use, safety-critical dosage or disease advice must not be guessed; show source/context and encourage confirmation with a qualified local agriculture professional or product label.
- Keep advisory suggestions separate from confirmed farm records.

## 7. Stock and operations

Track paddy stock by variety and, when enabled, godown/location. Roadmap scope includes transfers, reconciliation, bardana, transport, weighing, loading/unloading, and operational expenses.

## 8. Trust, privacy, and reliability

- Preserve paper-register workflows during adoption; support printable/exportable records.
- Clearly mark drafts, confirmed transactions, and AI suggestions.
- Keep an audit trail for edits and corrections.
- Provide backup and restore with user-visible status.
- Isolate each business/farm's data and enforce role-based access before multi-user rollout.
- Offline capture and safe sync are core requirements; conflicts must be visible and resolvable.
- Never claim cloud backup, encryption, access control, or offline sync is implemented unless verified.

## 9. Multi-user access and customer-installed app

- Business owners, staff, and customers install the same Paddy App from the same distribution channel; there is no separate customer build.
- A business owner creates a trading workspace, manages staff roles, and invites each customer to link their verified Google identity to exactly one party account in that workspace.
- Customers sign in with Google and receive a private, read-only customer portal for their own statements, business-issued sales/invoices, payments, receipts, and outstanding balance.
- A customer invitation must be explicit, single-use, expiring, and revocable. Pending or revoked invitations expose no private records.
- Customers cannot view other customers, suppliers, stock, staff, internal reports, or the full business ledger. UI filtering alone is insufficient; API authorization and database row-level security must enforce the boundary.
- One person may be a customer in one business and an owner in another. Workspaces and permissions remain separate when switching.
- Customers cannot edit business-issued financial entries. Any future payment submission or dispute flow requires a separate audited workflow.

## 10. Non-goals for the first MVP

- Do not force customers to replace paper registers immediately.
- Do not require users to understand accounting software terminology.
- Do not prioritize advanced AI predictions before ledger correctness.
- Do not mix Paddy App identity or data with ELARA; they are separate projects.

## 11. MVP acceptance journeys

**Trader:** create a party, record a paddy purchase using local units, record payment or credit, see resulting stock and party ledger, inspect the arithmetic, and export/backup the records. The same journey must be possible manually without voice.

**Farmer:** create a farmer and field, record a crop and season, log one farm activity and its cost, then view a simple field/season expense summary. The same journey must be possible manually without voice.
