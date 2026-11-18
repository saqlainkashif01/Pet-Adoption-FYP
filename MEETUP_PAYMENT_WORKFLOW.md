# Meetup, map, verification and payment testing

Updated 9 November 2026. Main database: MySQL `pet_adoption` on port 3306.

## Start the updated app

Stop the old Flutter run with Ctrl+C, then run from the project root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
```

The backend was restarted after applying the database migration. Existing records
were retained. No real funds were transferred during testing.

## Meetup workflow

1. The adopter signs in and completes the lifestyle questionnaire. The donor
   lists a pet; an admin approves/publishes it before public adoption requests.
2. The adopter contacts the owner from pet details. In the conversation, either
   participant can propose a meetup for that pet and adopter.
3. Set a public meeting place and date/time. Search the address with Enter or the
   Search icon; the first result moves the pin. Select another matching result
   or tap the map to refine it, then confirm the location.
4. Each participant confirms only their own acceptance. A donor cannot accept
   on behalf of an adopter, or vice versa. The creator's acceptance is now saved
   when the meetup is created. Changing time/location clears both confirmations
   so that both people can confirm the revised arrangement.
5. Profile → Meetups shows the saved arrangements. Pending schedules a meetup;
   Applied requests administrator verification. These are request states, not
   approval decisions. The adopter can submit the adoption application and
   verification documents through the corresponding meetup actions.
6. Admin → Application Config reviews submitted adoption applications. Admin →
   Meetup Config → Secure Meetup and Meetup Verification review the associated
   verification records. Payment verification is a separate action under Payments.

For meetups created before the acceptance fix, reopen the meetup and explicitly
confirm/save your acceptance. A lost earlier choice cannot be reconstructed.

## Bank/JazzCash/Easypaisa payment workflow

This is a real-transfer evidence workflow. The app does not charge cards, move
funds, hold balances, or automatically verify bank settlement.

### Donor

1. Open Profile > Send / view payment requests.
2. Select a named adopter who has sent you a chat message. A meetup is optional;
   linked meetups must match the selected adopter and be accepted by the donor.
3. Enter the PKR amount and your receiving bank/JazzCash/Easypaisa account details.
4. Send and check the success message naming the recipient. One open direct
   request per donor/adopter pair is allowed; linked requests are one per meetup.

### Adopter

1. Open Profile > Payment requests from donors. This global inbox refreshes
   every 15 seconds while open, regardless of which meetup you previously opened.
2. Review the donor name, amount and receiving account details.
3. Transfer using your external bank/wallet app, then submit the transaction
   reference and receipt. The submission awaits admin verification.
4. If rejected, read the reason and submit corrected evidence.

### Administrator

1. Open Admin Dashboard → Payments → Payment Requests.
2. Inspect the submitted receipt, requested amount, recipient account and
   transaction reference. Compare them against the actual recipient bank/wallet
   statement. A screenshot alone does not establish that funds arrived.
3. Select Verify funds received, check the confirmation and verify. The server
   records the reviewing admin and creates the payment in one database transaction. Linked meetup requests also
   update the meetup Paid link.
4. Otherwise reject with a reason. Rejection does not record a completed payment.

Receipts require authentication and short-lived signed URLs. Unrelated users cannot list the request or
submit/review its proof. Requests and paid meetups are retained rather than being
deleted through the meetup delete action. Payment approval does not automatically
approve an adoption application or mark a pet adopted.

## Empty admin sections

At the time of this fix, the database contained zero pet health records and zero
adoption applications. Those empty lists are expected. Donors must save health
details and adopters must submit applications before records appear.

HealthInfo Config lists per-pet health records. General Config manages the
vaccination, disease and disability options. It is not appropriate to invent
health facts for pets just to populate a list. Admin list screens now explain
empty data, expose refresh actions and show load errors separately.

## Map service

The existing OpenStreetMap map now uses [Photon place search](https://github.com/komoot/photon).
The public demo permits moderate usage and does not guarantee availability.
Requests are explicit (Search/Enter), proxied by the backend, cached and spaced
at least 1.1 seconds apart per backend process. Configure `GEOCODING_API_URL` with
a Photon-compatible endpoint for a self-hosted or production service. OpenStreetMap
attribution remains visible. No Google API key was invented or embedded.

## Validation

- 19 backend tests passed, including geocoding normalization/cache and auth checks.
- Four real-MySQL integration tests passed for health records, publication/
  favourite/ownership controls, and transfer payments/meetup acceptance.
- Nine Chrome UI tests passed, including named chat recipients, global inbox refresh,
  donor identity submission/privacy and: Enter relocates the marker; saved-pet expansion
  tiles have the required Material; adopter payment instructions; admin funds
  confirmation; donor request submission.
- Real lookup of Mozang Lahore returned Mozang, Lahore, Punjab, Pakistan at
  latitude 31.553745 / longitude 74.3141492, plus nearby alternatives.
- Payment integration used clearly labelled synthetic fixtures and receipts,
  then removed them. It did not execute a bank/wallet transfer. Native mobile
  device payment-proof selection has not been separately tested in this update.

The Windows browser test server required the existing local CanvasKit resource
workaround. This test-only helper does not change production browser security.

See [PAYMENT_IDENTITY_FIXES.md](PAYMENT_IDENTITY_FIXES.md) for the updated identity review and privacy checks.
