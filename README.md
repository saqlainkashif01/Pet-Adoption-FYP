# Pet Adoption

Flutter application for adopters, donors and administrators, with a Node.js /
Express API and MySQL database. This guide installs an independent copy on a
**Windows 10/11 x64 laptop and runs it in Chrome**.

## Features and stack

- Adopter/donor signup and login; admin login through locally provisioned accounts.
- Pet listings, photos/downloads, favourites and admin approval/publishing.
- Chat, adoption applications, Pakistan meetup-location search and scheduling.
- Lifestyle questionnaire and rules-based pet matching.
- Dog/cat breed recognition: fine-tuned EfficientNetB3, 37 supported breeds,
  deployed as ONNX. ImageNet MobileNetV2 supports the animal gate/bird suggestions.
- User identity submission with CNIC front/back and administrator review.
- Bank/JazzCash/Easypaisa requests, receipt upload and administrator verification.

| Component | Technology |
| --- | --- |
| Client | Flutter / Dart, Provider, Hive |
| API | Node.js / Express, JWT authentication |
| Main database | MySQL 8.0 |
| Signup/reset and linked-account login | Firebase Authentication |
| Model runtime | ONNX Runtime for Node.js; Sharp image processing |
| Maps/search | OpenStreetMap / Photon-compatible geocoding |
| Payments | External bank/wallet transfer with manual receipt review |

The app does not move money itself. The adopter pays outside the app and submits
proof; an admin confirms actual receipt before verification. Lifestyle matching
is a scoring system, not a trained personality model.

## 1. Install prerequisites

Install these, then reopen PowerShell:

- Git for Windows: https://git-scm.com/downloads/win
- Node.js **24.x**, including npm: https://nodejs.org/ (local version: 24.22.0)
- MySQL Community Server **8.0**: https://dev.mysql.com/downloads/mysql/
- MySQL Workbench: https://dev.mysql.com/downloads/workbench/
- Google Chrome

Workbench is the client; the MySQL **server/service must also be running**.
Flutter **3.47.9** is installed below into this project's .tools directory.
Allow approximately 8 GB RAM and 10 GB free storage; these are suggested
allowances, not measured minimum requirements.

Python, TensorFlow, Colab and Android Studio are unnecessary for Chrome testing.
Internet is required for package installation, Firebase and online maps.

## 2. Clone this private repository

The owner must grant your GitHub account access. Use a new destination folder;
authenticate when Git Credential Manager prompts.

~~~powershell
cd C:\
git clone https://github.com/devmujahid007/Pet-Adoption.git
cd C:\Pet-Adoption
~~~

Do not copy another laptop's node_modules, virtual environments or .tools.
The runtime models and metadata are already in **backend/models**; no training,
conversion or model download is required.

## 3. Install Flutter and backend dependencies

Run from C:\Pet-Adoption:

~~~powershell
New-Item -ItemType Directory -Path .tools -Force | Out-Null
git clone --depth 1 --branch 3.47.9 https://github.com/flutter/flutter.git .tools/flutter
if ($LASTEXITCODE -ne 0) { throw 'Flutter SDK installation failed' }
& .\.tools\flutter\bin\flutter.bat config --enable-web
& .\.tools\flutter\bin\flutter.bat doctor

Push-Location backend
npm.cmd ci
if ($LASTEXITCODE -ne 0) { throw 'Backend dependency installation failed' }
Pop-Location
~~~

Clone the SDK only once. The launch script expects it at
.tools/flutter/bin/flutter.bat. Android/Visual Studio warnings in Flutter Doctor
do not block Chrome testing. Flutter dependencies install on first launch.

## 4. Create a MySQL database and application user

In Workbench, connect as your laptop's MySQL root user at localhost:3306.
Execute this SQL, replacing the password and using the same value in .env:

~~~sql
CREATE DATABASE IF NOT EXISTS pet_adoption
  CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;

CREATE USER 'pet_adoption_app'@'127.0.0.1'
  IDENTIFIED BY 'REPLACE_WITH_YOUR_DB_PASSWORD';

GRANT ALL PRIVILEGES ON pet_adoption.*
  TO 'pet_adoption_app'@'127.0.0.1';
~~~

If this user already exists, use ALTER USER instead of CREATE USER:

~~~sql
ALTER USER 'pet_adoption_app'@'127.0.0.1'
  IDENTIFIED BY 'REPLACE_WITH_YOUR_DB_PASSWORD';
~~~

**Fresh installation:** leave the database empty. Setup imports
database/bootstrap.sql with schema, animal types and breeds, then applies
migrations. Accounts and pet listings start empty.

**Restore current records instead:** before db:setup, use Workbench >
Server > Data Import > Import from Self-Contained File. Choose
database/current-data.sql and the empty pet_adoption schema, then Start Import.
Continue with the migrations below. Matching media is in backend/uploads.
Do not import a full snapshot over a populated database.

database/pet_adoption_db.sql is the historical supplied dump, not the current
snapshot. Its duplicate at the project root is excluded from Git.

## 5. Configure backend/.env

Run once, then edit:

~~~powershell
Copy-Item backend/.env.example backend/.env
notepad backend/.env
~~~

Set these values:

~~~dotenv
APP_PORT=3000
APP_HOST=127.0.0.1
DB_SERVER_MODE=existing
DB_HOST=127.0.0.1
DB_PORT=3306
DB_USER=pet_adoption_app
DB_PASS="REPLACE_WITH_YOUR_DB_PASSWORD"
MYSQL_DB=pet_adoption
ACCESS_TOKEN_SECRET=REPLACE_WITH_RANDOM_SECRET_1
REFRESH_TOKEN_SECRET=REPLACE_WITH_RANDOM_SECRET_2
FIREBASE_WEB_API_KEY=REPLACE_WITH_MATCHING_FIREBASE_WEB_API_KEY
~~~

Generate two different signing secrets; paste one into each secret setting:

~~~powershell
node -e "const c=require('crypto'); console.log(c.randomBytes(48).toString('hex')); console.log(c.randomBytes(48).toString('hex'));"
~~~

DB_SERVER_MODE=existing uses your MySQL service, rather than the old isolated
server on port 3307. Keep this setting for this guide. Restart the backend
after changing .env.

### Firebase configuration

Signup creates Firebase Email/Password accounts; linked-user login and password
reset depend on Firebase. MySQL remains the main application database.

For a quick collaborator test, retain frontend/lib/firebase_options.dart and
ask the owner for the matching Firebase **web API key** for backend/.env.
Email/Password must be enabled. Check the project's Authentication authorized
domains for localhost. The two installations then share Firebase accounts but
have separate MySQL databases. A Firebase account alone does not create its
profile in the second MySQL database.

For independent Firebase ownership:

1. Create a Firebase project and register a web app.
2. Enable Authentication > Sign-in method > Email/Password.
3. Install/sign into the Firebase CLI and configure Flutter using FlutterFire:

   ~~~powershell
   & .\.tools\flutter\bin\cache\dart-sdk\bin\dart.exe pub global activate flutterfire_cli
   cd frontend
   & ..\.tools\flutter\bin\cache\dart-sdk\bin\dart.exe pub global run flutterfire_cli:flutterfire configure --platforms=web
   cd ..
   ~~~

4. Put its matching web API key in backend/.env. Configure any enabled
   Firestore app-config/version settings for your project.
5. Create new test accounts. Firebase UIDs imported from a different Firebase
   project do not authenticate automatically against the new one.

Admin accounts provisioned by the script below use MySQL login and do not
require Firebase account provisioning.

## 6. Initialize tables and create an administrator

From C:\Pet-Adoption:

~~~powershell
Push-Location backend
npm.cmd run db:setup
if ($LASTEXITCODE -ne 0) { throw 'Database setup failed' }

$env:ADMIN_NAME='Administrator'
$env:ADMIN_EMAIL='admin@gmail.com'
$env:ADMIN_PASSWORD='ChooseYourOwn@12345'
node scripts/create-admin.js
if ($LASTEXITCODE -ne 0) { throw 'Admin creation failed' }
Remove-Item Env:ADMIN_NAME,Env:ADMIN_EMAIL,Env:ADMIN_PASSWORD
Pop-Location
~~~

Replace the admin password before execution; the script requires 12-72 bytes.
Create each admin only once. If restoring a snapshot with an existing admin,
use that login or provision a different Gmail address. Duplicate email means
that account already exists.

There is no public admin signup; use the normal login screen.
Do not run db:seed: that old script is restricted to pet_adoption_local and
its historical example.com accounts do not meet current Gmail-only validation.

## 7. Start the app

~~~powershell
cd C:\Pet-Adoption
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
~~~

The script applies database updates, starts the API if needed, resolves Flutter
packages and opens Chrome.

| Address | Purpose |
| --- | --- |
| http://localhost:8080 | Flutter application |
| http://localhost:3000/api/healthz | Backend/database health |
| 127.0.0.1:3306 | MySQL |

Keep the terminal open. Initial compilation may take several minutes. The helper
maps the folder to P: to handle spaces/apostrophes in Windows paths.
If P: is occupied, use a free letter:

~~~powershell
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1 -Drive Q
~~~

Check the API from a second PowerShell window:

~~~powershell
Invoke-RestMethod http://localhost:3000/api/healthz
~~~

Expect success: True, service: pet-adoption, database: connected.
For backend only:

~~~powershell
powershell -ExecutionPolicy Bypass -File scripts/run-local.ps1 -BackendOnly
~~~

## 8. Test the main workflow

1. Sign in with the provisioned admin.
2. Sign up donor/adopter accounts with valid @gmail.com addresses and Pakistani
   phone numbers starting 03 (11 digits). Signup returns to login.
3. Donor: add a pet, photo, breed and care/health details.
4. Admin: approve/publish. Adopter: browse, add/remove favourites, download a photo
   and check breed suggestions.
5. Adopter: complete the lifestyle questionnaire and message the donor.
6. Arrange a meetup and submit an adoption application. Each participant confirms
   their own acceptance; admin reviews submitted applications/verification.
7. Donor: Profile > Send / view payment requests. Select the adopter who has
   messaged you, enter the receiving account and amount, then send.
8. Adopter: Profile > Payment requests from donors. Transfer externally and submit
   the reference/receipt. Admin: check actual funds received before verification.
9. Either role: Profile > My identity verification. Submit own address and both
   CNIC sides. Admin: User Config > Identity Verification to review.

Fresh installations have no pets, applications, identities or payments until
you create them; empty sections are expected.

## Subsequent runs and updates

Start MySQL, then run:

~~~powershell
cd C:\Pet-Adoption
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
~~~

After pulling source updates, reinstall backend dependencies and restart:

~~~powershell
git pull --ff-only
Push-Location backend
npm.cmd ci
Pop-Location
~~~

Stop Flutter with Ctrl+C. To stop the project backend too:

~~~powershell
powershell -ExecutionPolicy Bypass -File scripts/stop-local.ps1
~~~

Data is retained and the existing MySQL service remains running.

## Troubleshooting

| Problem | Check |
| --- | --- |
| GitHub repository not found | Owner must invite your account; authenticate as that account. |
| Flutter SDK missing | Complete step 3; install inside .tools/flutter. |
| MySQL connection refused | Start MySQL Server; match the port in .env (3306 here). |
| MySQL access denied | Match the password and 127.0.0.1 user grant from step 4. |
| Demo seeding restricted | Set DB_SERVER_MODE=existing; do not run db:seed. |
| Signup/reset unavailable | Check matching Firebase configuration, API key and Email/Password provider. |
| Admin email already exists | Use its existing login or create a different Gmail admin account. |
| No available pets | Add a listing; check admin approval, Live status and availability. |
| Imported photos missing | Restore the snapshot's matching backend/uploads files. |
| Port 3000/8080 occupied | Stop the relevant old project server before relaunching. |
| P: already used | Add -Drive Q or choose another free drive letter. |

## Tests and layout

Backend tests:

~~~powershell
cd backend
npm.cmd test
cd ..
~~~

Integration tests write temporary fixtures to MySQL; inspect their configuration
before running. The older full integration command includes a suite restricted
to pet_adoption_local. Chrome UI tests exist under frontend/test. The original
Windows browser test runner needed a local CanvasKit-serving workaround; browser
tests do not establish Android/iOS behavior.

| Path | Contents |
| --- | --- |
| frontend/ | Flutter source, assets, platform projects and pubspec.lock |
| backend/ | Express source, scripts, tests and package-lock.json |
| backend/models/ | Trained Keras model, ONNX models and metadata |
| backend/uploads/ | Media matching the current snapshot |
| database/bootstrap.sql | Fresh-install schema/reference catalogue |
| database/current-data.sql | Current-record snapshot at repository preparation |
| database/001_*.sql through 004_*.sql | Additional migrations |
| scripts/ | Windows run, stop, build and sharing helpers |

Dependencies, SDKs, Python environments, caches, logs, build output and local
.env are ignored. Lockfiles, models, database SQL and media are included.
Exclusion does not delete anything from the original working installation.
Android scripts contain the original laptop's SDK/emulator paths; adapt those
before native Android use. Chrome is the quickest supported setup path.

See [payment/identity flow](PAYMENT_IDENTITY_FIXES.md),
[meetups](MEETUP_PAYMENT_WORKFLOW.md), [custom model](CUSTOM_MODEL_IMPORT.md)
and [manual tests](MANUAL_TEST_PLAN.md) for more detail.

