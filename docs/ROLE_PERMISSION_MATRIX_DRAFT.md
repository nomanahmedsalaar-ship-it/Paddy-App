# Role and Permission Matrix (Draft)

**Status:** Proposed baseline for owner review. Not a final authorization policy until approved.  
**Scope:** Paddy App workspace-level access. Backend enforcement is mandatory; UI visibility is not a security boundary.

## 1. Roles

- **Owner:** Full control of one workspace, including membership, roles, settings, records, exports, and closure/ownership transfer.
- **Manager:** Day-to-day business administration and operational records. Cannot transfer ownership, remove the owner, or change owner-only security settings.
- **Accountant:** Financial records, receipts/payments, party balances, accounting reports, and approved financial corrections. No membership administration by default.
- **Operator:** Routine data entry for parties, purchases, sales, weighing, stock movements, and supporting documents. Cannot manage members or perform privileged financial corrections.
- **Viewer:** Read-only access to explicitly permitted business records and reports.

## 2. Proposed permission matrix

Legend: **Full** = create/read/update/post as allowed by workflow; **Read** = view only; **Limited** = restricted actions; **No** = denied by default.

| Capability | Owner | Manager | Accountant | Operator | Viewer |
|---|---|---|---|---|---|
| View workspace dashboard | Full | Full | Full | Limited | Read |
| Edit workspace profile/settings | Full | Limited | No | No | No |
| Invite members | Full | Limited | No | No | No |
| Change roles / suspend members | Full | No | No | No | No |
| Transfer ownership / close workspace | Full | No | No | No | No |
| Manage parties and contacts | Full | Full | Limited | Full | Read |
| View party ledgers | Full | Full | Full | Limited | Read |
| Create purchase/sale drafts | Full | Full | Limited | Full | No |
| Post purchases/sales | Full | Full | Limited | Limited | No |
| Record weighing/quality observations | Full | Full | Read | Full | Read |
| Record receipts/payments | Full | Limited | Full | Limited | No |
| Reverse posted financial entries | Full | No | Limited | No | No |
| Manage inventory/godowns | Full | Full | Read | Limited | Read |
| Post stock adjustments | Full | Limited | No | Limited | No |
| View financial reports | Full | Full | Full | No | Limited |
| Export workspace data | Full | Limited | Limited | No | No |
| Review/confirm historical imports | Full | Full | Limited | Limited | No |
| View audit history | Full | Limited | Limited | No | No |

"Limited" must be mapped to explicit operations and conditions before coding; it must never mean unrestricted access.

## 3. Mandatory authorization rules

1. Every request is authenticated and authorized on the backend.
2. Every business-owned record is scoped to a workspace.
3. The server derives accessible workspace membership from the authenticated user; it does not trust a workspace ID supplied by the client.
4. Every API operation checks both workspace membership and the specific permission.
5. A user cannot grant themselves a role or escalate privileges by modifying a client request.
6. At least one active Owner must remain in each workspace.
7. Ownership transfer requires explicit confirmation, audit event, and a transaction-safe process.
8. Member removal/suspension must revoke access on subsequent server-side checks.
9. Export, attachment download, import confirmation, posting, and reversal are separately authorized actions.
10. All denied access attempts should be logged safely without recording secrets or unnecessary personal data.

## 4. Financial and stock workflow gates

- Draft creation/editing and posting are separate permissions.
- Posted financial transactions cannot be silently edited or deleted.
- Reversal/adjustment requires a reason and references the original record.
- A role that can view a ledger does not automatically gain permission to record payments.
- Stock count and adjustment permissions are separate from ordinary stock viewing.
- Import extraction does not authorize posting; confirmation is a separately protected action.

## 5. Questions requiring owner decision

1. Should Managers be allowed to post purchases and sales, or only prepare them for Owner approval?
2. Should Accountants be allowed to post purchases/sales, or only handle payments and financial corrections?
3. Should Operators be allowed to record receipts/payments up to a configurable limit?
4. Should Viewers see all financial amounts, or should the Owner be able to hide sensitive financial values?
5. Should export permission be separately configurable per member?

## 6. Required automated tests

- Each role is tested against every protected API operation.
- Cross-workspace reads and writes are rejected even if a valid record ID is supplied.
- Role escalation attempts are rejected.
- Removing/suspending a member immediately blocks protected operations.
- A Viewer cannot post, edit, reverse, export, or invite.
- An Operator cannot access owner-only membership/security operations.
- A Manager cannot transfer ownership or remove the Owner.
- Every successful privileged action creates the required audit event.
