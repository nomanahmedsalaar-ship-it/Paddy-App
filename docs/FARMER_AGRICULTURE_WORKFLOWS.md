# Farmer & Agriculture Workflows

This document turns the Farmer & Agriculture module requirements into practical workflows for local farmers. The interface should feel like speaking to a helpful munshi, not filling out complicated forms.

## Design rules

- Start with the farmer's words and familiar local terms; support Urdu, Roman Urdu, and English.
- Keep a paper-diary style manual path alongside voice.
- Use large buttons, short questions, clear quantities, and local units configured per farm.
- Do not assume all farms use the same land, weight, water, or crop-input units.
- Separate a spoken suggestion or draft from a saved farm record.
- Ask the farmer to confirm costs, purchases, payments, harvest quantities, and other important entries.
- A farmer can use the basic diary without buying inputs through the app or connecting to a particular supplier.

## Workflow A — Register a farmer and their land

1. Create a farmer profile with name and preferred language; collect only contact details needed for the service.
2. Add one or more farms/fields with a farmer-chosen field name and location description.
3. Record land area and its unit (for example, acre or hectare); store the unit explicitly.
4. Record whether the land is owned, rented, or operated under another locally used arrangement.
5. Read back the profile and field details for confirmation.

**Voice example:** "Munshi, meri nayi zameen ka record banao. 12 acre hai, gaon ke paas wali."

**Acceptance checks:** farmer can add multiple fields; area and unit remain visible; editing a field does not overwrite historical crop records.

## Workflow B — Start a crop season

1. Select the farmer and field.
2. Choose crop and variety from a configurable list; allow a locally named variety.
3. Record season/year and sowing or transplanting date when known.
4. Optionally enter expected harvest date and expected yield as estimates.
5. Mark estimates clearly; do not present them as actual results.

**Voice example:** "Is 12 acre mein chawal ki fasal ka naya season shuru karo."

**Acceptance checks:** each crop season is linked to a field; multiple seasons can be retained as history; unknown dates remain blank rather than guessed.

## Workflow C — Record farm activity and input use

Supported activity categories include land preparation, seed, sowing/transplanting, irrigation, fertilizer, spray/pesticide, weeding, labour, machinery, fuel, and other work.

For each activity capture, where relevant:
- Date and field/crop season.
- Activity type and short description.
- Input/product name and quantity/unit.
- Supplier and cost/payment status, if purchased.
- Labour or machinery cost where applicable.
- Notes and optional receipt/photo attachment.

**Voice example:** "Munshi, aaj khet number do mein diesel par 4,000 rupay aur mazdoori par 2,500 rupay lage."

**Acceptance checks:** one activity can contain separate cost lines; totals are calculated by deterministic code; the farmer can inspect and correct the draft before saving.

## Workflow D — Irrigation diary

Record field, date, irrigation method, duration or turn details, water source where relevant, and related diesel/electricity/labour cost. Local irrigation terms should be configurable during field research.

**Voice example:** "Kal wale khet ko pani diya tha, diesel ka kharcha 1,800 rupay likho."

The assistant must ask which field if that is unclear. It must not infer a date from "kal" without a reliable local date/time context.

## Workflow E — Harvest and sale

1. Select field and crop season.
2. Record harvest date and quantity with explicit unit.
3. Optionally record grade/quality, moisture, storage location, and notes.
4. Record sale separately with buyer, rate, quantity, deductions, payment, and balance.
5. Link the harvest lot to a trader/mill transaction only with user permission and a traceable reference.

**Voice example:** "Munshi, is khet se 180 maund chawal nikla."

**Acceptance checks:** harvest quantity is not automatically treated as sold quantity; stored, sold, and remaining quantities reconcile; every deduction is visible.

## Workflow F — Farmer account and season summary

Provide a simple view of:
- Total recorded input and operating costs.
- Harvest quantity and yield per configured land unit.
- Sales revenue and amounts received/outstanding.
- Advances, loans, and other liabilities only when explicitly recorded.
- Gross margin calculated from recorded revenue and selected recorded costs.

Clearly explain what is included and excluded. Do not label gross margin as final net profit if rent, family labour, depreciation, financing, or other costs are missing.

**Voice example:** "Munshi, is season mein meri fasal par kitna kharcha hua aur kitni aamdani hui?"

## Workflow G — Reminders

Allow farmers to set reminders for activities they choose, such as irrigation turns, field visits, or planned input application. Reminders are user-entered plans, not automatic agronomic instructions. The app must not prescribe pesticide dosage or treatment based on an unverified guess.

## Data integrity and safety

- Store original transaction/activity records and maintain an edit history.
- Show drafts separately from confirmed records.
- Confirm financial entries before saving; confirm deletion explicitly.
- Keep farm records private to the farmer and authorized team members.
- Support printable/exportable season summaries so records can be compared with paper diaries.
- Offline entry and sync conflict handling must be tested before being advertised as reliable.
- External weather, soil, pest, and market data must show source and timestamp when integrated. If unavailable, say so.

## Pilot acceptance checklist

A farmer unfamiliar with apps should be able, with spoken or manual assistance, to:
- [ ] Register themselves and one field.
- [ ] Start a crop season.
- [ ] Record an input purchase and one farm activity.
- [ ] Record irrigation and its cost.
- [ ] Record harvest quantity separately from sale.
- [ ] View field/season expenses and a transparent income summary.
- [ ] Print or export a summary and compare it with their paper diary.
