# Paddy App

Paddy App is a mobile-first business management application for paddy traders, commission agents, brokers, aggregators, and merchants.

The first client target is a **native Android app built with Flutter (Dart) and Kotlin for Android-specific integrations**. The default interface language is English, with Urdu and Sindhi available as optional languages.

## Product goals

- Make everyday paddy trading operations easy to record and review.
- Keep each business workspace and its data isolated.
- Support owners, managers, accountants, operators, and read-only users with role-based permissions.
- Track parties, purchases, sales, payments, paddy quality, inventory, godowns, bardana, transport, and reports.
- Help businesses digitize existing paper-register history through reviewed imports.
- Preserve an audit trail for important financial and stock changes.

## Planned technology

- **Android app:** Flutter / Dart
- **Android-native integration:** Kotlin
- **Authentication:** Google Sign-In (implementation follows completion of Google Cloud OAuth configuration)
- **Backend and database:** To be selected and documented before production data features are implemented.

## Current status

This repository is at the project foundation stage. Product requirements, roadmap, and Hermes execution instructions are documented. The native Android project and working authentication have not yet been implemented.

## Development principles

1. Keep business data isolated by workspace on the server, not merely hidden in the UI.
2. Verify Google identity tokens on the backend; never trust a client-only login result.
3. Do not store Google client secrets in the mobile application.
4. Require user review and confirmation before importing scanned or AI-recognized historical records.
5. Use auditable transactions for accounting and inventory; avoid silently editing posted records.
6. Test calculations, permissions, migrations, and imports before release.

## Project documentation

- [Product requirements](docs/PRODUCT_REQUIREMENTS.md)
- [Implementation roadmap](docs/ROADMAP.md)
- [Hermes execution guide](docs/HERMES_EXECUTION_GUIDE.md) — Hermes must read and follow this before working.
