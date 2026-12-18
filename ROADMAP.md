# Paddy App Development Roadmap

This roadmap is the agreed direction for Paddy App. Phases are outcome-based, not calendar promises. A phase is complete only when its acceptance criteria are implemented, tested, and documented.

## Phase 0 — Product foundation and field validation
**Goal:** make sure we are solving the actual workflow of local paddy traders.

- [ ] Interview traders, commission agents, and mill operators who currently use paper registers.
- [ ] Map one real transaction from purchase through weighing, quality assessment, payment, stock, and account balance.
- [ ] Record local vocabulary, Sindhi/Urdu/Roman Urdu phrases, units, deductions, and common calculation rules.
- [ ] Confirm the first pilot customer and obtain permission to test with sample or anonymized records.
- [ ] Audit the existing prototype and document what works, what is incomplete, and what is unsafe to rely on.

**Exit criteria:** validated workflow, glossary, sample ledger, and a prioritized first-release scope.

## Phase 1 — Reliable digital register (MVP)
**Goal:** make the app useful even before advanced AI is available.

- [ ] Simple register-like home screen, large buttons, readable numbers, minimal typing.
- [ ] Party, supplier, buyer, and customer ledgers.
- [ ] Paddy purchase and sale entries.
- [ ] Weight, maund/kg/bag units, and explicit configurable conversions.
- [ ] Payments, advances, credit, outstanding balances, and transaction history.
- [ ] Stock by paddy variety.
- [ ] Daily totals and basic printable/exportable reports.
- [ ] Offline-first data capture, safe local persistence, and backup/restore.
- [ ] Edit/correction history and clear confirmation for financial changes.

**Exit criteria:** a trader can complete and verify a full basic trading day without losing or silently changing records.

## Phase 2 — Quality, weighing, and operations
**Goal:** capture the details that affect real paddy settlements.

- [ ] Quality entry: variety, moisture, broken grain, dirt/foreign matter, colour, and defects.
- [ ] Configurable deductions and settlement calculations, always showing the breakdown.
- [ ] Weighbridge/tola scale workflow and gross, tare, and net weight.
- [ ] Godown/location stock transfers and stock reconciliation.
- [ ] Bardana/bag tracking, transport, loading/unloading, and other expenses.
- [ ] More detailed purchase, sale, and stock reports.

**Exit criteria:** quality and weight adjustments are traceable and independently verifiable against the trader's register.

## Phase 3 — Digital Munshi voice assistant
**Goal:** let users operate the ledger by speaking naturally.

- [ ] Voice input and spoken responses in Sindhi, Urdu, and Roman Urdu.
- [ ] Understand paddy-specific business terms, names, units, and common speech variations.
- [ ] Convert speech into a structured draft transaction.
- [ ] Ask follow-up questions when party, quantity, rate, unit, or other required information is missing.
- [ ] Read back the complete entry and calculation before saving.
- [ ] Save, search, and report only after explicit user confirmation where records are changed.
- [ ] Voice queries for balances, purchases, sales, stock, and daily summaries.
- [ ] Graceful text/manual fallback when speech recognition or internet is unavailable.

**Exit criteria:** tested real-world voice workflows achieve reliable transcription and correct structured entries, with no unconfirmed financial writes.

## Phase 4 — Multi-user business and cloud services
**Goal:** support teams and protect business records across devices.

- [ ] Secure sign-in and business/workspace setup.
- [ ] Owner, manager, accountant, and worker roles with least-privilege access.
- [ ] Separate business/customer data; no cross-account leakage.
- [ ] Reliable sync, conflict handling, backups, and restore drills.
- [ ] Audit log for important changes and user actions.
- [ ] Optional sharing of statements and receipts through suitable channels.

**Exit criteria:** multiple authorized users can work on one business safely, including reconnecting after offline work.

## Phase 5 — Web, Android, and iOS rollout
**Goal:** deliver a consistent experience on the devices traders use.

- [ ] Responsive web/PWA experience.
- [ ] Android release and device testing on affordable phones.
- [ ] iOS release and device testing.
- [ ] Urdu/Sindhi typography, right-to-left layout where appropriate, accessibility, and low-bandwidth optimization.
- [ ] Installation, onboarding, help, and recovery instructions in local languages.

**Exit criteria:** supported platforms pass release checks and pilot users can install and use the product without developer assistance.

## Phase 6 — Advanced intelligence and business modules
**Goal:** add useful intelligence only after the underlying records are dependable.

- [ ] Natural-language business questions and explainable reports.
- [ ] Profit and cash-flow analysis with transparent formulas.
- [ ] Demand/stock insights and anomaly flags, clearly labelled as suggestions.
- [ ] Rice mill, agriculture, livestock, poultry, and other business modules only after separate customer discovery.
- [ ] Optional integrations where they demonstrably reduce manual work.

**Exit criteria:** every insight is traceable to business records and is presented as decision support, not an unquestionable answer.

## Release gates (apply to every phase)

- [ ] Automated tests for calculations, ledger integrity, permissions, and data migration.
- [ ] Backup and restore verified.
- [ ] No known data-loss or cross-business privacy issue.
- [ ] Manual test on a low-cost Android phone and weak/absent internet where applicable.
- [ ] User acceptance with at least one real trader workflow.
- [ ] Documentation and known limitations updated.
- [ ] Do not label a phase or release complete based only on a successful demo.

## Priority rule

**Trust and correct accounts first; voice convenience second; advanced AI and extra modules later.** The Digital Munshi must never invent a transaction, hide a calculation, or change financial records without the user's confirmation.
