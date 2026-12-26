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

## Get the Android test APK

Every push to this branch and every pull request targeting `main` runs the Android workflow. It creates the Android project files, runs Flutter widget tests, builds a debug APK, and uploads it as the `paddy-app-android-debug` artifact.

To download it:
1. Open the repository's **Actions** tab.
2. Open the latest **Android test APK** run for this branch.
3. Under **Artifacts**, download `paddy-app-android-debug`.
4. Extract the ZIP and install `app-debug.apk` on your Android phone.

This is a debug APK for testing only, not a signed production release.
