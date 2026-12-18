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

The first screen lets a user choose Trader or Farmer and opens a large-button Digital Munshi workspace preview. Transaction, authentication, cloud sync, voice, and persistence are not implemented yet. Do not distribute this preview as a production bookkeeping app.

## Android APK

The repository workflow builds a debug APK for CI validation. A customer-ready APK requires implemented workflows, release testing, and a protected release-signing key. Never put signing secrets in source control.
