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

This first test build includes:
- Trader and Farmer workspace selection.
- Trader dashboard navigation.
- Purchase-entry form with supplier, paddy variety, quantity, unit, and PKR rate.
- Live quantity × rate calculation.
- Input validation and a read-back confirmation screen.

This is deliberately a small UI prototype. Confirming a purchase does **not** save it permanently. Login, database persistence, offline ledger, sync, voice, and local AI are not part of this first phone test. Do not use it for real business accounts.

The app interface uses Urdu/Roman Urdu and English wording. Sindhi language and voice support are not in scope.

## Automated quality checks

Pushes affecting `mobile/` run `flutter analyze` and `flutter test` in GitHub Actions. These checks do not package an APK. APK generation will happen at the dedicated release milestone, after the agreed app scope and release checks are complete.
