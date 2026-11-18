# Payment inbox and identity verification

Updated 9 November 2026. Existing MySQL records were preserved.

1. Adopter: send the donor a chat message first.
2. Donor: Profile > Send / view payment requests. Choose the named adopter,
   enter the receiving account and amount, then send. The confirmation names
   the selected adopter. A meetup is optional; a linked meetup must be accepted.
3. Adopter: Profile > Payment requests from donors. Review the donor name,
   amount and account details. Pay using the external bank/wallet app, then
   submit the transaction reference and receipt. Submission awaits admin review.
4. Admin: Payments > Payment Requests. Check actual funds received before
   verifying, or reject with a reason. Verification creates one ledger entry.
5. Donor and adopter: Profile > My identity verification. Enter your address
   and upload both CNIC sides. Submit and check the pending-review confirmation.
6. Admin: User Config > Identity Verification. Review and approve or reject.

Payment pages show the account's full inbox and refresh every 15 seconds while
open. Donors can select only active adopters who have messaged them, with names
and account IDs visible. One open direct request per donor/adopter pair is
allowed; linked requests remain limited to one per meetup.

Identity pages load only the signed-in user's own record. Donor submissions
cannot overwrite an adopter's meetup identity. Donors cannot read adopter CNICs
or private verification addresses. Private images require both a signed link
and an authorized login; copied CNIC links return HTTP 403 to another user.
Payment receipts remain visible to the payer, requesting donor and admin.

Validation: 19 backend tests, four real-MySQL integration tests and nine Chrome
UI tests passed. Test records were removed. No actual bank transfer was executed;
bank settlement requires manual confirmation. Native mobile receipt selection
was not separately tested in this update.

Restart the Flutter app to load the updated screens:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
```
