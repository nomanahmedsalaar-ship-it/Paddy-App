# Paddy App Development Roadmap

This roadmap is the agreed direction for Paddy App. Phases are outcome-based, not calendar promises. A phase is complete only when its acceptance criteria are implemented, tested, and documented.

## Phase 0 — Product foundation and field validation
**Goal:** validate real workflows with traders and farmers.

- [ ] Interview paddy traders, commission agents, farmers, and mill operators who use paper registers or diaries.
- [ ] Map a trader transaction from purchase through weighing, quality, payment, stock, and account balance.
- [ ] Map a farmer season from land/field setup through inputs, irrigation, labour, harvest, sale, and net result.
- [ ] Record local vocabulary, Urdu/Roman Urdu phrases, local units, deductions, crop practices, and accounting rules.
- [ ] Confirm pilot users and obtain permission to test with sample or anonymized records.
- [ ] Audit the existing prototype and document what works, what is incomplete, and what is unsafe to rely on.

**Exit criteria:** validated trader and farmer workflows, glossary, sample ledgers, and prioritized first-release scope.

## Phase 1 — Reliable digital register and farmer diary (MVP)
**Goal:** useful core records before advanced AI.

- [ ] Register-like home screen, large buttons, readable numbers, minimal typing.
- [ ] Party, supplier, buyer, farmer, and customer ledgers.
- [ ] Paddy purchase and sale entries; payments, advances, credit, balances, and transaction history.
- [ ] Weight, maund/kg/bag units, explicit configurable conversions, and paddy stock by variety.
- [ ] Farmer profile, farm/field records, land area and local units.
- [ ] Crop and season diary with sowing date and basic activity/cost entries.
- [ ] Daily trader totals and basic farmer field/season expense summaries.
- [ ] Printable/exportable records, offline-friendly capture, safe local persistence, and backup/restore.
- [ ] Edit/correction history and confirmation for financial changes.

**Exit criteria:** a trader can verify a basic trading day and a farmer can maintain a basic field diary and cost record without data loss.

## Phase 2 — Paddy quality and farm operations
**Goal:** capture real operational details that affect settlement and crop costs.

- [ ] Paddy quality: variety, moisture, broken grain, dirt/foreign matter, colour, and defects.
- [ ] Configurable deductions and settlement calculations with visible breakdown.
- [ ] Weighbridge/tola workflow; gross, tare, and net weight.
- [ ] Godown transfers, stock reconciliation, bardana, transport, loading/unloading.
- [ ] Farmer inputs: seed, fertilizer, pesticide/spray, fuel, machinery, labour, water/irrigation, rent, and transport.
- [ ] Field-wise input use, irrigation/activity log, and expense allocation.
- [ ] Harvest quantity, quality, storage, and sale records.
- [x] Yield per field Acre/Hectare and season cost summaries (initial offline implementation; separate Maund/Kg/Bora results, no automatic conversion).
- [x] Category-wise farm activity expense totals and append-only amount correction history with reason/timestamp.
- [x] Append-only harvest quantity and crop-income amount corrections; original values remain unchanged and corrected values feed yield and season financial summaries.
- [x] Append-only purchase-total, sale-total, payment-amount, and manual party-ledger corrections. Sale/payment/manual Khata corrections post compensating ledger entries atomically. Purchase amount correction currently affects its displayed effective total only; purchase-to-stock/supplier-ledger posting, purchase quantity correction, and sale quantity/stock correction remain outstanding.

**Exit criteria:** paddy adjustments and farm costs/yield can be traced to their source entries and checked against paper records.

## Phase 3 — Digital Munshi voice assistant
**Goal:** users operate trader and farm records by speaking naturally.

- [ ] Voice input and spoken responses in Urdu, Roman Urdu, and English.
- [ ] Understand paddy trading and agriculture vocabulary, names, units, and speech variations.
- [ ] Turn speech into structured draft entries; ask follow-up questions for missing details.
- [ ] Read back transaction, calculation, or farm activity before saving.
- [ ] Explicit confirmation before financial writes or important record changes.
- [ ] Voice questions about balances, purchases, sales, stock, crop activities, input costs, harvest, and field summaries.
- [ ] Manual/text fallback when speech recognition or internet is unavailable.

**Exit criteria:** real-world voice workflows produce reliable structured records without unconfirmed financial writes or guessed farm data.

## Phase 4 — Multi-user business and farm services
**Goal:** support families, farm teams, and trading businesses securely.

- [ ] Secure Google sign-in and separate business/farm workspaces.
- [ ] Owner, manager, accountant, farm supervisor, worker, and external customer roles with least-privilege access.
- [ ] Owner and customers use the same Paddy App installation; owner invites a verified customer identity to exactly one party account.
- [ ] Customer portal exposes only that customer's own statement, sales/invoices, payments, receipts, and balance; no access to other parties or internal business data.
- [ ] Customer invitation is single-use, expiring, revocable, and grants no data access while pending.
- [ ] Separate farm, business, and customer data; no cross-account leakage.
- [ ] Reliable sync, conflict handling, backups, and restore drills.
- [ ] Audit log for important changes and user actions.
- [ ] Optional sharing of farmer statements, expense summaries, and receipts.

**Exit criteria:** authorized teams can work across devices safely, including reconnecting after offline work.

## Phase 5 — Web, Android, and iOS rollout
**Goal:** deliver a consistent experience on devices users already have.

- [ ] Responsive web/PWA.
- [ ] Android release and affordable-phone testing.
- [ ] iOS release and device testing.
- [ ] Urdu typography, right-to-left layout where appropriate, accessibility, and low-bandwidth optimization.
- [ ] Local-language onboarding, help, installation, and recovery instructions.

**Exit criteria:** supported platforms pass release checks and pilot users can use the product without developer assistance.

## Phase 6 — Agricultural intelligence and expanded business modules
**Goal:** add decision support only after dependable records and validated local data exist.

- [ ] Crop/season dashboards, yield and cost comparisons, and transparent gross-margin reports.
- [ ] Reminders for crop activities and input planning.
- [ ] Optional weather, soil, and market data integrations with source, timestamp, and location shown.
- [ ] Carefully scoped crop guidance; no guessed pesticide dosage or unsupported diagnosis.
- [ ] Rice mill, livestock, poultry, and other modules only after separate customer discovery.
- [ ] Natural-language reports and insights clearly labelled as suggestions.

**Exit criteria:** every insight is traceable to farm/business records or identified external data and is presented as decision support, not certainty.

## Release gates (apply to every phase)

- [ ] Automated tests for calculations, ledger integrity, permissions, and data migration.
- [ ] Backup and restore verified.
- [ ] No known data-loss or cross-business privacy issue.
- [ ] Manual testing on low-cost Android and weak/absent internet where applicable.
- [ ] User acceptance with at least one real trader and one farmer workflow before claiming both modules ready.
- [ ] Documentation and known limitations updated.
- [ ] Do not label a phase or release complete based only on a successful demo.

## Priority rule

**Trust and correct records first; voice convenience second; advanced AI and extra modules later.** The Digital Munshi must never invent a transaction, hide a calculation, or change financial records without confirmation. Farm guidance must never be presented as verified local fact when it is not.
