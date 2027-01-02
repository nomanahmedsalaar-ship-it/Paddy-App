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

The app now starts with Google Sign Up / Login, validates the ID token through the Paddy backend, stores the revocable Paddy session in platform secure storage, restores an existing session, supports logout, and guides a new account through Farmer / Trader / Mixed workspace creation. The current Trader/Farmer pages and purchase-entry form are still previews; confirmed entries are not persisted. Cloud sync, voice, farmer diary capture, and the production ledger remain incomplete. Do not distribute this preview as a production bookkeeping app.

## Android APK

The repository workflow builds a debug APK for CI validation. A customer-ready APK requires implemented workflows, release testing, and a protected release-signing key. Never put signing secrets in source control.


## Authentication configuration

Configure a Google OAuth **Web application client ID** and use the same value in the backend's `GOOGLE_CLIENT_ID` and the Flutter build's `GOOGLE_SERVER_CLIENT_ID`. The Android app must also be registered in the same Google Cloud project with its package name and signing SHA-1 fingerprint. Never put a Google client secret in the mobile app.

Configure the backend URL at build time, or enter it on the sign-in screen:

```bash
flutter run \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=YOUR_WEB_CLIENT_ID \
  --dart-define=PADDY_API_BASE_URL=https://your-paddy-api.example
```

The app requires HTTPS for non-local servers. Plain HTTP is accepted only for localhost and the Android emulator's `10.0.2.2` development bridge. The backend must have migrations `0011`, `0012`, and `0013` applied and the private runtime-role grants documented in `docs/AUTH_CLOUD_DATA_ARCHITECTURE.md`.

## Checks

Run `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`, and `flutter test`. The Flutter CI workflow runs these checks only; it does not build an APK.
