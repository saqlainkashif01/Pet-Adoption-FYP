# Pet Adoption project report

## Identity and architecture

This is a **Flutter application**, with a **Node.js/Express REST API** and **MySQL database**. Android is built and tested; Chrome startup, login and API-backed home are now verified too. It is not a conventional HTML/React website. iOS and desktop have not been runtime verified.

The product connects adopters and donors. Its code includes listings, favourites, profiles, pet health, applications, meetups, verification, messaging, payments and administration. A feature's presence in source does not mean its entire UI workflow has been tested.

| Layer | Source |
| --- | --- |
| Flutter entry | frontend/lib/main.dart |
| Screens | frontend/lib/views/ |
| State and presentation logic | frontend/lib/viewModel/ |
| Models | frontend/lib/models/ |
| API and local storage | frontend/lib/services/ |
| Configuration | frontend/lib/helpers/constants.dart |
| Express entry | backend/app.js |
| Routes and business logic | backend/api/ |
| Validation | backend/validation/ |
| SQL connection | backend/config/database.js |
| Database setup and sample data | backend/scripts/ |
| Original SQL and migrations | database/ |
| Windows startup and build helpers | scripts/ |

Flutter uses Provider/view models, Hive/shared preferences, HTTP, Firebase and Stripe-related packages. The server uses Express, mysql2, Joi, bcrypt, JWT and Multer. Older backend documentation described an unrelated stack and was inaccurate.

## Database

The supplied dump contained nine tables and nine users, with no listings. Its root copy is unchanged. Setup imports it only into an empty database, then adds missing tables and columns without replacing existing rows. The completed local schema contains 20 tables covering profiles, animal types/breeds, pets, favourites, health/reference information, messages, applications, meetups, verification and payments.

The isolated database pet_adoption_local runs at 127.0.0.1:3307 using its own data directory under .tools/mysql-data and a scoped application account. The existing MySQL80 service on 3306 was not reconfigured. Three demo users and three listings were added; supplied accounts were retained. Setup is repeatable, but MySQL DDL is not transactional: back up important data before future changes.

## Repairs completed

- Separated Flutter, backend and SQL into frontend/, backend/ and database/.
- Installed local Flutter, Java 17 and Android NDK tooling; corrected SDK paths and built ARM64/x86_64. A mapped drive works around native-tool quoting problems with the project path.
- Fixed API host configuration, client/server route mismatches, multipart headers, numeric IDs, response decoding, token refresh responses and media URLs.
- Corrected startup service initialization and loading overlay timing; improved login keyboard submission.
- Repaired listings, approval/filtering, favourites and health joins; added missing workflow tables and APIs.
- Added authenticated media handling, readiness checks, compatibility routes and request logging that omits credential bodies.
- Added Stripe test intent handling with provider confirmation before payment recording. Missing keys return unavailable rather than fake success.
- Added private database startup, repeatable migration/sample data scripts, Android build/run helpers and automated checks.

## Verified results

| Check | Result |
| --- | --- |
| API/database health | HTTP 200; database connected |
| Backend routing tests | 5 passed |
| Real SQL workflow test | 1 passed |
| Flutter model tests | 4 passed |
| Flutter analysis | Zero errors; 116 warnings/info remain |
| Android debug build | Successful |
| Android runtime | Successful demo login; adopter home and API-loaded listings observed on emulator |

The integration test exercises actual registration/login, references, listing creation/approval including Bird, image upload/retrieval, favourites, profile updates, health, meetups, applications, verification, secure meetup records and messages. It also verifies unconfigured Stripe returns 503 without storing a payment. Temporary fixtures are cleaned up. API checks do not prove all mobile screens work end to end.

APK: frontend/build/app/outputs/flutter-apk/app-debug.apk, 244,199,447 bytes.
SHA-256: E3EC3E8ED2B64CD7F9C6DE9145F5359492423528B67A1DBCC4A318BBB6B2E5CA.

Runtime evidence: artifacts/android-startup.png and artifacts/android-home.png. Logs: frontend/analysis.log, frontend/test-results.log and frontend/build-android.log.

## Remaining integration and release work

Chrome compatibility work on 3 November 2026 isolated the native TensorFlow Lite import using conditional exports, kept browser logging in the console, skipped native filesystem initialization on web, guarded platform checks, and added browser blob image previews/uploads. `scripts/run-chrome.ps1` handles the mapped drive and starts the local stack. `.vscode/` contains a Chrome debug configuration. A web build succeeded and Chrome demo login loaded all three listings with HTTP 200 responses from the real API; no JavaScript exceptions occurred during that check. Screenshot: `artifacts/chrome-runtime.png`. Automatic classification stays Android-only, with an explicit browser message. Broader browser feature coverage still requires testing.

The local development stack runs; this is not production readiness certification. Stripe requires the owner's matching test keys and a provider-backed transaction test. Firebase initialization was observed, but all signup/reset, notification and cloud permissions workflows have not been verified. Firebase-linked login now verifies the provider password and synchronizes the SQL hash after reset; the provider flow has mocked regression coverage and still requires a real email/account test. Location-dependent and realtime features need device testing.

The 3 November role update closes the audited ownership gaps in accounts/profiles, chat, health, meetups, verification and reference-data writes; public Admin signup is disabled. Refresh sessions now use hashed, expiring, rotated tokens stored in MySQL. See ROLE_UPDATES.md for implementation details and regression results. A broader security review is still required. Media privacy/content validation, HTTPS, rate limits, backups, production secrets, release signing and analyzer warnings need attention before public deployment. The APK is debug-signed. Additional web workflows, iOS and desktop require separate checks.

See README.md for startup, demo credentials and configuration.


## Adopter, donor and admin follow-up

See [ROLE_UPDATES.md](ROLE_UPDATES.md) for the current role permissions, mobile workflow fixes, database changes, test evidence and remaining device/provider checks. Earlier screenshots and APK hashes above describe the previous build.
