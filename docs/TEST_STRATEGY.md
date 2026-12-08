# Test Strategy and Acceptance Criteria

**Status:** Initial test plan. This is a verification plan, not evidence that tests have already been implemented or passed.

## 1. Test pyramid

### Unit tests
Run without network access or a real backend. Cover:
- Decimal-safe money and quantity calculations.
- Unit conversion and rounding boundaries.
- Gross, tare, and net weight calculations.
- Quality deduction previews and posted calculation snapshots.
- Partial payment allocation and remaining balances.
- Stock movement arithmetic and lot availability.
- Date, required-field, and input validation.

### Widget tests
Verify:
- English is the default locale.
- Urdu and Sindhi can be selected and rendered without broken layouts.
- Forms show the selected unit beside every quantity.
- Validation errors are understandable and actionable.
- Destructive or irreversible actions require an explicit confirmation.
- Loading, empty, offline, and error states are visible.

### Integration tests
Use an isolated test backend/database and test accounts. Cover:
- Google authentication token verification.
- Workspace creation and membership lifecycle.
- Server-side role authorization.
- Workspace isolation on every protected read and write.
- Purchase-to-stock and sale-to-stock flows.
- Payment allocation and party balance updates.
- Attachment authorization and import confirmation.
- Sync retries and duplicate request handling.

### End-to-end tests
Cover the highest-value user journeys on an Android emulator/device:
1. Sign in, create a workspace, and reopen the app.
2. Add a party and opening balance.
3. Record a purchase with multiple lines and quality observations.
4. Confirm received stock is visible in the correct lot/godown.
5. Record a sale against available stock.
6. Record a partial receipt/payment and verify the remaining balance.
7. Review a historical import and confirm only selected valid rows.
8. Switch language and verify core screens remain usable.

## 2. Mandatory security tests

- User A cannot read User B's private workspace data without membership.
- A member cannot access a workspace by changing an ID in a request.
- Viewer cannot create, edit, post, reverse, or delete protected records.
- Operator cannot perform owner-only membership or settings actions.
- Removing a member revokes access on subsequent server requests.
- A suspended member cannot use an old session to continue accessing data.
- Attachment download requires current workspace authorization.
- Invalid, expired, wrong-audience, or tampered Google ID tokens are rejected.
- Logs and error responses do not disclose tokens, secrets, or private records.

## 3. Mandatory accounting and inventory tests

- A partial payment reduces the outstanding amount by exactly the allocated amount.
- An unapplied receipt remains available as an advance/credit and is not silently discarded.
- Over-allocation is rejected unless an explicit credit workflow is used.
- Reversing a posted transaction restores the appropriate ledger effect and preserves the original record.
- A sale cannot consume more stock than is available unless an explicitly approved negative-stock policy exists.
- A godown transfer reduces source stock and increases destination stock by the same normalized quantity.
- A stock adjustment requires a reason and records the actor.
- Repeated submission of the same request does not post duplicate financial or stock events.
- Rounding behavior is deterministic at boundary values and is documented.

## 4. Reliability and offline tests

Once offline functionality is designed:
- Draft entries remain available after app restart.
- Retrying a request after a timeout does not duplicate a posted transaction.
- Two devices editing the same draft produce a visible conflict or safe merge; neither silently loses data.
- Conflicting posted financial/stock events are rejected or reconciled through explicit business rules, never last-write-wins.
- A failed upload can resume without creating duplicate attachments.
- Sync status and unresolved conflicts are visible to the user.

## 5. CI expectations

For every pull request or implementation commit, run the checks relevant to changed code. The initial Flutter pipeline should include:
- Dart formatting verification.
- Flutter static analysis.
- Flutter unit and widget tests.
- Build verification for the Android debug target where CI capacity permits.

Backend CI, when selected, should include:
- Formatting and linting.
- Unit and integration tests.
- Database migration up/down or forward-migration verification.
- Authorization and workspace-isolation tests.

Do not mark a check as passed unless the command completed successfully. Record skipped checks and the reason.

## 6. Release gates

A milestone is not complete until:
- Acceptance criteria are written and met.
- Relevant automated tests pass.
- Security-sensitive behavior is tested at the server boundary.
- Manual device checks are recorded for critical Android flows.
- Known limitations and skipped tests are documented.
- The roadmap is updated with evidence, not assumptions.
