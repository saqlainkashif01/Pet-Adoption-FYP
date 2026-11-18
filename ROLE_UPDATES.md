# Adopter, donor and admin updates — 3 November 2026

This update repairs existing adoption workflows. It does not add buying/selling features or deploy the application.

## Implemented

| Area | Changes |
| --- | --- |
| Accounts | Public signup accepts Adopter and Donor only; matching profiles are created in the same database transaction. Account edits and deletion check ownership. Partial mobile updates preserve omitted account fields. |
| Sessions | API routes accept access tokens only, resolve current roles from MySQL and reject deleted/disabled accounts. Refresh tokens expire after 30 days, are stored as hashes in MySQL, rotate once per refresh, and are revoked at logout. Mobile expiry values now use timestamps; active sessions refresh before expiry. |
| Password recovery | The screen requests an email reset link instead of claiming to directly change the password. For Firebase-linked accounts, the backend checks the current Firebase password at login and synchronizes the SQL hash after success. Firebase UID claims during signup are verified against the provider. |
| Adopter | Search retains its source results, restores results after clearing text, and applies text search within selected animal/breed results. Favourites respect unpublished listings. Applications are private to the applicant, their meetup donor and admins. Changing an application resets its review status. |
| Donor | Profile edits are restricted to their owner/admin. Health changes require ownership of the pet. Listing edits validate basic fields and animal/breed consistency. Meetups must refer to the real listing owner and a valid adopter. |
| Chat | Replaced calls to a nonexistent Socket.IO server with authenticated REST sends and five-second polling. Inbox responses now match the mobile contact model. Sending impersonation, unrelated conversation access and editing/deleting another sender's messages are blocked. Drafts are retained when sending fails; polling stops when the chat closes. |
| Meetups | Lists and individual records check participation. A participant cannot accept on the other participant's behalf or replace the pet/participants. Rescheduling clears both acceptances. Coordinates and verification-request state are persisted. Fixed mobile meetup response decoding. |
| Verification | Identity/address documents use signed links valid for 15 minutes rather than unrestricted static URLs. General user-verification records are owner/admin only. Secure meetup records are participant/admin only; evidence changes are adopter/admin only. Mobile verification uploads are awaited and reported on failure. |
| Admin | Reference-data changes require Admin. Admins can disable profiles, review applications and persist secure-meetup approval/rejection decisions. Changed secure evidence requires a new review. User updates preserve at least one admin, create the new role profile when needed and revoke refresh sessions on role changes. Accounts with pet/meetup/payment history cannot be blindly deleted. |
| Media | Uploads enforce file-size, extension and image-header checks; invalid image uploads are removed. Document URLs reject missing/tampered signatures. |

## Database and configuration

Run `node backend/scripts/setup-db.js` against another development installation before using these changes. The existing local development database has already been updated without removing existing rows.

Setup adds `database/003_sessions.sql`, meetup coordinates/verification-request fields, and secure-meetup review fields. Firebase-linked login requires `FIREBASE_WEB_API_KEY` in `backend/.env`; the local environment uses the application's existing public Firebase web key. No service-account credentials were introduced. Implementation follows the [Firebase Auth REST API](https://firebase.google.com/docs/reference/rest/auth).

Existing sessions created before this update may require signing in again. Logout revokes the refresh session and clears local credentials; an already issued access token can remain valid until its one-hour expiry. Uploaded document links grant temporary access to whoever possesses the link, so they must not be shared publicly.

## Validation

- Five backend routing tests passed.
- The expanded integration scenario passed against the real private MySQL database, exercising 98 HTTP requests across adopter, donor, admin and unrelated-user accounts. Coverage includes normal workflows and rejected cross-account access, refresh-token rotation/replay/logout, disabled accounts, private documents, invalid uploads and secure-meetup review.
- Six Flutter tests passed: four existing model tests plus search restoration/filtering and chat send/refresh/polling cleanup regressions.
- Android debug APK rebuilt successfully with Java 17 and the offline Gradle cache (`BUILD SUCCESSFUL`, 677 tasks). The initial Flutter wrapper attempt selected Android Studio's incompatible Java 25; the successful build used the project's Java 17 without changing system settings.
- Full Dart analysis reported zero errors and 105 remaining warnings/info items at the recorded check. These are not all resolved by this update.
- Firebase password-reset synchronization was tested with a mocked external provider and real SQL-backed login. No reset email was sent and no real Firebase account was changed by these tests.
- Evidence: `artifacts/role-update-backend-tests.log`, `artifacts/role-update-integration-tests.log`, and `artifacts/role-update-analysis.txt`.
- APK: `frontend/build/app/outputs/flutter-apk/app-debug.apk` (207,261,523 bytes); SHA-256 `35C77E6DF5AC9805136245410FC1AC7A5770AA2DE962A415EF0863AA8AA23B18`. Build log: `artifacts/role-update-android-build.log`.
- The existing local Node backend was restarted after checking its exact process/app path; its database health check passed. Every temporary `P:` mapping created for tests/builds was removed afterward.
- Emulator follow-up: ADB initially reported the emulator offline; reconnect restored its transport and the boot-status check returned `1`. App-launch and APK-install commands subsequently stalled and were cancelled. Installation and the three role screens were not verified on the emulator; no emulator reset or physical-phone installation was performed.

## Still requires external or device validation

- Complete signup/reset email delivery and login using an owner-controlled Firebase account, including Firebase console settings.
- A provider-confirmed Stripe test payment with matching credentials. Payments remain test-mode; no live payment setup was added.
- Full adopter, donor and admin screen journeys on Android devices, including location permissions, intermittent connectivity, multi-device interaction and document viewing after signed links expire.
- A broader security/release review, including rate limiting, secure device token storage, old data consistency, and account/email lifecycle handling across Firebase and MySQL. Changing a Firebase-linked email through the generic SQL profile update is blocked until a verified email-change flow exists.

These checks establish local regression coverage, not complete real-world certification of every module.
