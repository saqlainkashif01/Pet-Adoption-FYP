# Local testing update — 7 November 2026

The repaired project is the version to test. The repositories in `references/` are comparison copies, not replacement applications.

## Changes

- Pet details fetch the donor's public contact card by ID, so contacting a donor no longer calls the private email lookup or crashes when the contact is missing.
- Meetup screens decode API objects and lists, handle empty conversations, clear previous meetup state, choose the latest conversation meetup, and receive pet/participant names from the API.
- Payments and applications are fetched for the selected meetup. Another meetup's payment/application cannot unlock its confirmation controls. Profile details use the linked record IDs and retain saved location names.
- Payment confirmation relies on the server's provider check. The client no longer sends a forbidden `Paid` update. Payment creation has a database lock and Stripe idempotency key; payment and meetup status are saved in one transaction. Browser payment attempts show a platform message.
- Signup can resume after Firebase succeeds but the SQL request is interrupted. A failed response no longer deletes a potentially valid Firebase account. Login/signup await credential persistence. Frontend/API password rules now agree, including `?` and a 72-character maximum.
- Refresh failures distinguish expired credentials from service/connectivity failures. Image uploads and response streams have time limits.
- Location acquisition has a timeout. Map selection remains available when location permission is denied. Chrome displays coordinates when native reverse geocoding is unavailable.
- Failed image-model initialization releases waiting requests and leaves manual animal/breed selection available.
- Startup configuration failures show a retry screen instead of leaving a blank screen. Saved-session startup dismisses its loading overlay without waiting for the destination route to close. Required local storage initialization fails explicitly. Removed the unused certificate-validation bypass.
- Standalone document verification avoids an empty meetup URL; meetup linking and upload failures are checked before reporting success.

## Verified

| Check | Result |
| --- | --- |
| Backend tests | 6 passed |
| Real local MySQL workflow | Passed; 113 HTTP requests, with temporary fixtures cleaned up |
| Flutter tests | 12 passed |
| Flutter analysis | Zero errors; 100 existing warnings/informational items remain |
| Android debug APK | Built successfully with Java 17 and the offline Gradle cache |
| Android emulator | Final APK installed and launched; login screen observed after a data-preserving cold boot |
| Web release build | Successful |
| Chrome runtime | Adopter, donor and admin login/home and saved-session reload passed; zero captured JavaScript runtime exceptions |

The payment scenario uses the real SQL/API implementation with a simulated Stripe response. It checks session reuse, amount mismatch rejection, provider confirmation, and duplicate confirmation. It does not make a real charge. Firebase password reset synchronization also uses a simulated provider in the integration test.

Evidence is in `artifacts/local-readiness-*.log`, `artifacts/local-readiness-browser.json`, and the three `artifacts/local-readiness-chrome-*.png` screenshots.

APK: `frontend/build/app/outputs/flutter-apk/app-debug.apk`.
SHA-256: `28EB478DD781DB36EC444E4555BC5A5517180DA7A73B3EC4AA2E43FC1395DB4E`.

## Run and test

A compiled preview was left running at http://127.0.0.1:8080 with the API/database running locally. The isolated headless browser used for automated testing was closed. If that preview is still using port 8080 when starting a Flutter development session, add `-Port 8081` to `run-chrome.ps1`.

From the project root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/verify-local.ps1
```

This starts the local API/database and runs backend, database integration, Flutter regression, and analysis checks. It uses the project SDK and mapped drive. It preserves existing database rows and prepares the development demo accounts.

For a normal Flutter Chrome development session:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
```

For Android:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-local.ps1
```

Demo emails: `demo.adopter@example.com`, `demo.donor@example.com`, `demo.admin@example.com`. Password: `PetAdopt@123`.

Recommended manual journey:

1. As donor, create a pet with a gallery image, animal/breed and health details.
2. As admin, approve the listing. As adopter, find it, add/remove a favourite, and contact the donor.
3. Exchange messages in two separate browser profiles or devices.
4. Create a meetup, select its map location, reschedule it, and confirm each participant separately.
5. Submit an application and verification images. Review them as admin; check rejection and resubmission too.
6. Open another meetup and verify that earlier applications/payments do not appear as its own.
7. Test logout, restart, incorrect credentials, and stopping/restarting the API during a request.
8. On Android, test gallery access and location denied/allowed, then image classification and manual selection.

## Remaining limits

This is a local test build, not a guarantee that every screen and physical-device workflow is correct.

- Real signup/reset email delivery needs an owner-controlled Firebase project with email/password authentication enabled and matching frontend/backend configuration. Existing supplied cloud-project ownership has not been established.
- Real Stripe testing needs matching test secret/public keys. Live payments are intentionally not enabled. PaymentSheet is guarded on Chrome; use Android for configured card testing.
- Push notifications and biometric sign-in are not implemented workflows in this codebase; installed packages alone do not provide those features. Chat uses the local REST API with polling, not Firestore or Socket.IO.
- Automatic image classification is Android-only in the current browser-compatible implementation. Chrome supports manual animal/breed entry.
- The full Android runtime journey and physical-device permissions still require verification. The emulator needed a data-preserving cold boot before APK installation and launch succeeded. iOS/desktop were outside this local Android/Chrome update.

No public deployment, live payment, real email delivery, or production-readiness certification is claimed.
