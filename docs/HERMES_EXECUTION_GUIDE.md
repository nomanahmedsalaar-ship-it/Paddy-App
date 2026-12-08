# Hermes Execution Guide

This file is the working instruction source for Hermes when developing Paddy App. Read it before every new task and follow the linked product requirements and roadmap. If chat instructions conflict with this file, the repository owner’s latest explicit instruction wins.

## 1. Project identity and boundaries

- Product: Paddy App — a standalone paddy-business management application.
- Repository: https://github.com/nomanahmedsalaar-ship-it/Paddy-App
- Primary branch: `main`.
- Target first client: native Android application using Flutter/Dart, with Kotlin for Android-specific integrations.
- Default UI language: English. Urdu and Sindhi are optional languages.
- This project is separate from ELARA. Never add Paddy App features or code to ELARA.
- The repository is the source of truth for project requirements and implementation status.

## 2. Mandatory reading order

Before coding, read these files in full:

1. `README.md`
2. `docs/PRODUCT_REQUIREMENTS.md`
3. `docs/ROADMAP.md`
4. This file: `docs/HERMES_EXECUTION_GUIDE.md`

Also inspect the current repository tree, recent commits, existing code, tests, and CI workflows. Do not assume the repository still has the same contents as on your previous run.

## 3. How to execute work

- Work on `main` unless the owner explicitly changes this.
- Start from the actual repository state; never overwrite existing work without inspecting it.
- Follow the roadmap in order. Complete the earliest unfinished task that can be safely completed.
- Break work into small, reviewable tasks. Prefer a coherent working increment over large batches of speculative code.
- Before a major architectural choice (backend, database, hosting, sync engine, paid service, or data-retention policy), compare viable options, document cost and trade-offs, and ask the owner to decide. Do not silently lock the project into a paid service.
- Do not ask the owner to repeat requirements already written in the product requirements or prior approved repository decisions. Ask only for genuinely unresolved decisions.
- If blocked by Google Cloud Console or another action that requires the owner, explain the exact screen/action/value needed and pause that dependent step. Continue independent work where safe.
- Do not claim a feature or milestone is complete merely because its documentation or UI mock-up exists.
- Keep `docs/ROADMAP.md` updated as implementation and tests genuinely progress.

## 4. Initial implementation sequence

### First task: inspect and scaffold

1. Inspect the repo and confirm the working tree/branch.
2. Check whether Flutter SDK, Dart, Java, and Android tooling are available in the execution environment.
3. If Flutter is available, create the native Android Flutter project in the repository root without deleting existing documentation.
4. Use the proposed Android application ID `com.paddyapp.mobile` only as a provisional value; do not publish OAuth configuration until the owner confirms the final application ID.
5. Add standard Flutter project files, a minimal accessible English app shell, and a clear project structure.
6. Add formatting/static-analysis/test commands and CI for Flutter checks where feasible.
7. Run `dart format`, `flutter analyze`, and `flutter test`; report exact results. Do not report a command as passed if it was not run.
8. If the Flutter SDK is unavailable, do not fabricate generated Flutter files. Provide the exact environment blocker and continue with independent repository documentation/tests only.

### Google Sign-In milestone

Do not implement a fake login screen as if authentication works.

1. Wait for the owner to finish the Google Cloud project/OAuth setup and confirm the final Android application ID.
2. Generate the debug signing report using the Android Gradle wrapper (normally `./gradlew signingReport` from the Android project directory, or the Windows equivalent).
3. Give the owner the exact debug SHA-1 fingerprint and explain where to enter it in Google Cloud.
4. Add the Android OAuth client using the confirmed package/application ID and debug SHA-1.
5. Implement Google Sign-In using supported Flutter libraries and current platform configuration.
6. Never put a Google OAuth client secret in the mobile app or commit secrets/signing keys.
7. For production, verify Google ID tokens on the backend. A successful client-side callback alone is not authorization.
8. Test success, cancellation, offline/network failure, invalid token, sign-out, and expired-session behavior.

## 5. Engineering and safety rules

- Keep business data isolated by workspace on the backend. UI filtering alone is not security.
- Enforce role permissions server-side for every protected read/write.
- Use database migrations and document schema changes.
- Use decimal-safe money/quantity calculations and explicit unit conversion/rounding rules.
- Posted financial and stock transactions must be corrected through traceable reversal/adjustment flows, not silent destructive edits.
- Add automated tests for accounting calculations, stock movements, workspace isolation, roles, imports, and synchronization.
- Historical OCR/import output must always be reviewed and confirmed by an authorized user before posting.
- Never commit API keys, OAuth secrets, signing keystores, passwords, private user data, or real business records.
- Do not invent test results, build status, screenshots, credentials, or cloud configuration.
- Prefer free/open-source options where practical; clearly disclose unavoidable costs before adoption.
- Keep the app usable for people with limited digital literacy: clear labels, large touch targets, simple forms, visible units, and helpful validation.

## 6. Git and delivery rules

- Make focused commits with descriptive messages after the relevant checks pass.
- Do not force-push, rewrite shared history, delete branches, or remove user files.
- Do not merge unrelated changes or change repository visibility/settings.
- If a change is risky, destructive, introduces a paid dependency, or changes a previously approved product decision, stop and request owner approval first.
- At the end of each work session, report:
  - files changed;
  - features actually implemented;
  - commands/tests run and their exact pass/fail results;
  - commit SHA(s);
  - blockers and owner actions required;
  - next unfinished roadmap task.
- Update the roadmap checkboxes only when acceptance criteria have been met and evidence (tests/build/manual verification) is available.

## 7. Definition of done

A task is done only when its implementation is present, relevant tests/checks have been run, documentation is updated, and the result is committed. If any of these are missing, label it partial or blocked.

Start now with the first unfinished task in `docs/ROADMAP.md`, beginning with repository/environment inspection and the Flutter Android scaffold.
