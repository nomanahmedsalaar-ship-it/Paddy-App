# Paddy App mobile

Flutter application targeting Android first. The same Flutter codebase can support iOS later.

## Run locally

Install Flutter stable, then:

```bash
cd mobile
flutter pub get
flutter test
flutter run
```

## First phone-test prototype

The current development build includes:
- Trader and Farmer workspace selection.
- Trader dashboard navigation.
- Purchase-entry form with supplier, paddy variety, quantity, unit, and PKR rate.
- Exact integer-paisa calculation (quantity supports up to 3 decimal places; rate supports 2).
- Input validation and a read-back confirmation screen.
- Local SQLite storage for confirmed purchases, with a purchase register.
- Party register with Supplier/Customer/Both categories, optional phone number, and per-party khata.
- Offline khata entries with exact PKR paisa values, receivable/payable direction, and a calculated running balance.
- Sales entry and sales register linked to Customer/Both parties.
- Atomic sale + customer receivable posting: both records commit together or neither does.
- Payment/receipt entry and register for customer receipts and supplier payments.
- Atomic payment + party-ledger balance update with direction/category validation.
- Purchase-total, sale-total, payment-amount, manual khata-entry, and purchase/sale quantity corrections append immutable audit history with previous/new values, reason, and timestamp. Sale amount changes from quantity correction post a compensating customer-ledger entry atomically; corrected quantities flow into the local stock summary. Purchase records still have no linked supplier party, so supplier payable posting is not yet available.
- Stock summary combines opening stock + purchases - sales + manual increases/decreases, grouped by paddy variety and exact unit.
- Auditable opening-stock and stock-adjustment entries with mandatory reason/note and visible movement history; corrections are appended rather than silently overwriting earlier movements.
- No automatic Maund/Kg/Bora conversion, stock valuation, godown transfer, or sale-time stock blocking yet.
- Farmer workspace with a local farmer profile, field register, land area, land status, and crop-season diary.
- Crop-season activity register for land preparation, seed, fertilizer, spray, irrigation, labour, machinery, transport, and other work.
- Season-linked expenses stored as integer paisa, optional activity quantity/unit, date validation, and exact season expense totals.
- Category-wise season expense summaries and correction of an activity's final amount without overwriting its original entry; every correction stores the previous amount, new amount, reason, and timestamp in an append-only audit table protected against update/delete.
- Harvest register for paidawar quantity, Maund/Kg/Bora unit, quality, notes, and harvest date.
- Separate crop-sale income register with buyer, amount, optional sold quantity, and date; season net result is calculated as recorded income minus recorded activity expenses using integer paisa.
- Harvest quantity and farm-income corrections use append-only history with previous value, corrected value, mandatory reason, and timestamp; original records remain unchanged and effective values feed yield and financial summaries.
- Harvest yield, recorded income, recorded expenses, and net result are also shown per field Acre or Hectare; yield stays separated by Maund/Kg/Bora and unlike units are never silently converted or combined.
- SQLite schema version 13 with upgrade paths for purchase, party, sales, payment, stock, farmer, crop activity, harvest, income, and immutable correction history.

This is an early offline-ledger milestone, not a complete bookkeeping app. Records are stored only on the device; Google login, encrypted local storage, backup, cloud sync, complete inventory controls, purchase-to-stock/supplier-ledger posting, purchase supplier-party linking and payable posting, field-wise cost allocation, comprehensive profit reports, multi-user login/customer portal, voice, and AI are not ready. Do not use it for real business accounts.

The app interface supports Urdu, Roman Urdu, and English wording.

## Automated quality checks

Pushes affecting `mobile/` run `flutter analyze` and `flutter test` in GitHub Actions. These checks do not package an APK. APK generation will happen at the dedicated release milestone, after the agreed app scope and release checks are complete.
