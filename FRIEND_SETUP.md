# Share and run on another Windows laptop

For the GitHub clone workflow, use the step-by-step [README](README.md).
The ZIP instructions below are an alternative to cloning the repository.

This procedure makes an independent copy with the trained models and a fresh
MySQL database. It does not copy current users, pets, CNICs or payment receipts.
It uses Chrome, so Android Studio and Python are not required.

## Requirements

- Windows 10/11, 64-bit; Chrome; Git for Windows.
- Node.js 24.x (this laptop uses 24.22.0), including npm.
- MySQL Server 8.0 with its service running, plus Workbench for SQL setup.
  Workbench alone is not a database server.
- Flutter 3.47.9, installed by the commands below into `.tools/flutter`.
- Internet for SDK/packages, Firebase signup/reset and online maps.
- Suggested capacity: 8 GB RAM and 10 GB free space; these are practical
  allowances, not measured minimums. Ports 3000, 3306 and 8080 must be available.

The runtime models are in `backend/models`. Copy that directory completely,
including `pet_recognition_model.onnx`, its JSON metadata and
`mobilenetv2-12.onnx`. Do not rerun model conversion or replace the trained model
with a download. No Colab, TensorFlow or Python installation is needed to run
the existing ONNX models.

## On the original laptop: create a ZIP

Run in PowerShell from the project root. This creates a separate staging folder
in TEMP and leaves the working project and its data unchanged.

```powershell
Set-Location "D:\Saqlain's Project\Pet-Adoption"
$shareRoot = Join-Path $env:TEMP ('Pet-Adoption-share-' + (Get-Date -Format yyyyMMdd-HHmmss))
New-Item -ItemType Directory -Path $shareRoot | Out-Null
robocopy frontend "$shareRoot\frontend" /E /XD .git .dart_tool build /XF local.properties *.log
if ($LASTEXITCODE -ge 8) { throw 'Frontend copy failed' }
robocopy backend "$shareRoot\backend" /E /XD node_modules uploads .git /XF .env *.log
if ($LASTEXITCODE -ge 8) { throw 'Backend copy failed' }
robocopy database "$shareRoot\database" /E
if ($LASTEXITCODE -ge 8) { throw 'Database scripts copy failed' }
robocopy scripts "$shareRoot\scripts" /E
if ($LASTEXITCODE -ge 8) { throw 'Startup scripts copy failed' }
Copy-Item README.md,FRIEND_SETUP.md,PAYMENT_IDENTITY_FIXES.md,MEETUP_PAYMENT_WORKFLOW.md -Destination $shareRoot
```

Export the current **schema and reference catalogues only** into this staging copy, replacing its old
supplied SQL dump. Enter your original laptop's MySQL root password when asked.
This prevents old seed accounts and missing-image pet records being imported
on your friend's laptop. Animal types, breeds and health-option catalogues are
retained, but no user, pet, identity or payment records are copied. The two
export commands each prompt for your root password.

```powershell
$dumpExe = 'C:\Program Files\MySQL\MySQL Server 8.0\bin\mysqldump.exe'
& $dumpExe --host=127.0.0.1 --port=3306 --user=root -p --no-data --no-tablespaces --set-gtid-purged=OFF "--result-file=$shareRoot\database\pet_adoption_db.sql" pet_adoption
if ($LASTEXITCODE -ne 0) { throw 'Schema export failed; do not send this staging copy yet' }
$catalogueFile = Join-Path $shareRoot 'reference-catalogues.sql'
& $dumpExe --host=127.0.0.1 --port=3306 --user=root -p --no-create-info --no-tablespaces --set-gtid-purged=OFF "--result-file=$catalogueFile" pet_adoption animaltypes breeds vaccinations Disease Disability
if ($LASTEXITCODE -ne 0) { throw 'Reference catalogue export failed' }
[IO.File]::AppendAllText((Join-Path $shareRoot 'database\pet_adoption_db.sql'), "`r`n" + [IO.File]::ReadAllText($catalogueFile))
$zipPath = Join-Path ([Environment]::GetFolderPath('Desktop')) ('Pet-Adoption-share-' + (Get-Date -Format yyyyMMdd-HHmmss) + '.zip')
tar.exe -a -c -f $zipPath -C $shareRoot .
if ($LASTEXITCODE -ne 0) { throw 'ZIP creation failed' }
Write-Output $zipPath
```

Send the ZIP using USB or a private file-sharing link. Do not send the whole
`.tools` folder: it contains machine-specific database files, saved environment
copies and temporary state. The commands above also exclude uploads and `.env`.
Training notebooks and `model training files` are optional research material;
they are not required for app execution.

## On the friend's laptop: first-time setup

1. Install the required Node.js, Git, MySQL Server/Workbench and Chrome. Reopen
   PowerShell after installation so PATH changes are available.
2. Extract the ZIP into `C:\Pet-Adoption`. The root should directly contain
   `backend`, `frontend`, `database` and `scripts`, without another nested folder.
3. Run:

```powershell
Set-Location C:\Pet-Adoption
node --version
npm.cmd --version
git --version
New-Item -ItemType Directory -Path .tools -Force | Out-Null
git clone --depth 1 --branch 3.47.9 https://github.com/flutter/flutter.git .tools/flutter
if ($LASTEXITCODE -ne 0) { throw 'Flutter installation failed' }
& .\.tools\flutter\bin\flutter.bat config --enable-web
& .\.tools\flutter\bin\flutter.bat doctor
Push-Location backend
npm.cmd ci
if ($LASTEXITCODE -ne 0) { throw 'Backend dependency installation failed' }
Pop-Location
Copy-Item backend/.env.example backend/.env
notepad backend/.env
```

Missing Android SDK warnings in `flutter doctor` do not prevent Chrome testing.
If Flutter is already installed, it can be copied into `.tools/flutter` instead
of cloning; the current `run-chrome.ps1` expects that exact local SDK location.

### Create the friend's own database connection

In Workbench connect to the friend's MySQL server at `localhost:3306` as root.
Run the SQL below, replacing the password placeholder with a new strong
password. Do not reuse the original laptop's database credentials.

```sql
CREATE DATABASE IF NOT EXISTS pet_adoption
  CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
CREATE USER 'pet_adoption_app'@'127.0.0.1'
  IDENTIFIED BY 'REPLACE_WITH_NEW_DB_PASSWORD';
GRANT ALL PRIVILEGES ON pet_adoption.*
  TO 'pet_adoption_app'@'127.0.0.1';
```

If that user already exists, use `ALTER USER ... IDENTIFIED BY ...` instead of
`CREATE USER`. No manual table-by-table import is needed; `db:setup` handles it.

### Configure backend/.env

Set the following values, preserving any other required configuration:

```dotenv
APP_PORT=3000
APP_HOST=127.0.0.1
DB_SERVER_MODE=existing
DB_HOST=127.0.0.1
DB_PORT=3306
DB_USER=pet_adoption_app
DB_PASS="REPLACE_WITH_NEW_DB_PASSWORD"
MYSQL_DB=pet_adoption
ACCESS_TOKEN_SECRET=REPLACE_WITH_RANDOM_SECRET_1
REFRESH_TOKEN_SECRET=REPLACE_WITH_RANDOM_SECRET_2
FIREBASE_WEB_API_KEY=REPLACE_WITH_MATCHING_FIREBASE_WEB_API_KEY
```

Generate two random signing secrets and paste one on each secret line:

```powershell
node -e "const c=require('crypto'); console.log(c.randomBytes(48).toString('hex')); console.log(c.randomBytes(48).toString('hex'));"
```

The frontend currently uses `frontend/lib/firebase_options.dart`. For the
fastest private test, retain that configuration and set `FIREBASE_WEB_API_KEY`
to the matching web API key from that Firebase project. Its owner must permit
this use; Email/Password authentication must be enabled and localhost allowed
where required by Firebase Authentication settings. Both laptops then share
Firebase accounts, even though they have separate MySQL databases. Use new test
email addresses rather than assuming an account from the original MySQL copy
exists on the friend's laptop.

For a fully independent app, create a separate Firebase project, enable
Email/Password authentication, regenerate the Flutter Firebase configuration,
and use that project's matching API key in backend/.env. MySQL remains the main
application database; this configuration supports signup/reset/linked login.

### Create tables and an admin

Run from `C:\Pet-Adoption`:

```powershell
Push-Location backend
npm.cmd run db:setup
if ($LASTEXITCODE -ne 0) { throw 'Database setup failed' }
$env:ADMIN_EMAIL='admin@gmail.com'
$env:ADMIN_NAME='Administrator'
$env:ADMIN_PASSWORD='FriendAdmin@12345'
node scripts/create-admin.js
if ($LASTEXITCODE -ne 0) { throw 'Admin creation failed' }
Remove-Item Env:ADMIN_EMAIL,Env:ADMIN_NAME,Env:ADMIN_PASSWORD
Pop-Location
```

Choose a different admin password before use. It must contain 12-72 bytes for
this provisioning script. Run creation once; duplicate email means an account
already exists. Admin uses the normal login page; public admin signup is absent.
Do not run `db:seed`: that demo script is restricted to `pet_adoption_local`.

### Launch

```powershell
Set-Location C:\Pet-Adoption
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
```

This starts the backend, installs Flutter packages and opens Chrome at
`http://localhost:8080`. If P: is occupied, add `-Drive Q` (or another free letter).

Health check from a second PowerShell window:

```powershell
Invoke-RestMethod http://localhost:3000/api/healthz
```

Expect `success: True` and `database: connected`. Sign in with the newly created
admin. Create donor/adopter accounts through signup, create a pet and approve it
as admin to populate the fresh app. Model files are already included.

## Every later run

Start MySQL if it is stopped, then run only:

```powershell
Set-Location C:\Pet-Adoption
powershell -ExecutionPolicy Bypass -File scripts/run-chrome.ps1
```

External transfers remain manual: the app submits receipts for admin review;
it does not move bank/JazzCash/Easypaisa funds itself. Map search needs internet.
These instructions target Windows Chrome; the Android scripts include this
laptop's fixed Android SDK/emulator paths and need separate adaptation elsewhere.

If you also want to transfer current records, export the actual live database
and matching uploads together, with the users' permission. That is a different
package: it contains personal identity/payment information. Copying a source
folder alone does not copy the running MySQL server's current data.
