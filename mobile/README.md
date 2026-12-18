# Paddy App mobile

Flutter application for Android and iOS from one shared codebase.

## Run locally

Install Flutter stable, then:

```bash
cd mobile
flutter pub get
flutter test
flutter run
```

## Current preview

The app currently includes Trader/Farmer workspace selection and a trader purchase-entry preview with supplier, variety, quantity, selected unit, rate, a deterministic quantity × rate total, input validation, and an explicit read-back confirmation dialog. It does not yet persist the confirmed entry. Authentication, cloud sync, voice, farmer diary capture, and the production ledger are not implemented. Do not distribute this preview as a production bookkeeping app.

## Android APK

The repository workflow builds a debug APK for CI validation. A customer-ready APK requires implemented workflows, release testing, and a protected release-signing key. Never put signing secrets in source control.
