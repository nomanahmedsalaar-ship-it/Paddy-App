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
- Local SQLite storage and a purchase register that can read saved records after the database is reopened.

This is an early offline-ledger milestone, not a complete bookkeeping app. Records are stored only on the device; Google login, encrypted local storage, backup, cloud sync, sales, payments, stock, party balances, farmer records, voice, and AI are not ready. Do not use it for real business accounts.

The app interface uses Urdu/Roman Urdu and English wording. Sindhi language and voice support are not in scope.

## Automated quality checks

Pushes affecting `mobile/` run `flutter analyze` and `flutter test` in GitHub Actions. These checks do not package an APK. APK generation will happen at the dedicated release milestone, after the agreed app scope and release checks are complete.
