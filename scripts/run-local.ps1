param([switch]$Rebuild, [switch]$Headless, [switch]$BackendOnly,
  [string]$Device = 'emulator-5554', [string]$Avd = 'Small_Phone')
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$toolsDirectory = Join-Path $projectRoot '.tools'
& (Join-Path $PSScriptRoot 'start-local-database.ps1')
$databaseEnvironment = Get-Content -LiteralPath (Join-Path $projectRoot 'backend/.env') -Raw
if ($databaseEnvironment -match '(?m)^DB_SERVER_MODE=existing\s*$') {
  Write-Output 'Existing MySQL server selected; skipping automatic demo seeding.'
} else {
  & node (Join-Path $projectRoot 'backend/scripts/seed-demo.js')
  if ($LASTEXITCODE -ne 0) { throw 'Demo data setup failed.' }
}
$apk = Join-Path $projectRoot 'frontend/build/app/outputs/flutter-apk/app-debug.apk'
if (!$BackendOnly -and ($Rebuild -or !(Test-Path -LiteralPath $apk))) {
  & (Join-Path $PSScriptRoot 'build-android.ps1')
}
$health = $null
try { $health = Invoke-RestMethod 'http://127.0.0.1:3000/api/healthz' -TimeoutSec 5 } catch {}
if (!$health -or $health.service -ne 'pet-adoption' -or $health.database -ne 'connected') {
  if (Get-NetTCPConnection -State Listen -LocalPort 3000 -ErrorAction SilentlyContinue) {
    throw 'Port 3000 is already in use. Stop the previous backend before starting this project.'
  }
  $backendScript = Join-Path $projectRoot 'backend/app.js'
  $backendProcess = Start-Process -FilePath (Get-Command node).Source -ArgumentList ('"' + $backendScript + '"') -WorkingDirectory (Join-Path $projectRoot 'backend') -WindowStyle Hidden -RedirectStandardOutput (Join-Path $toolsDirectory 'api.stdout.log') -RedirectStandardError (Join-Path $toolsDirectory 'api.stderr.log') -PassThru
  Set-Content (Join-Path $toolsDirectory 'api-local.pid') $backendProcess.Id
  for ($attempt = 0; $attempt -lt 20; $attempt++) {
    try { $health = Invoke-RestMethod 'http://127.0.0.1:3000/api/healthz' -TimeoutSec 2 } catch {}
    if ($health.database -eq 'connected') { break }
    Start-Sleep -Milliseconds 500
  }
  if ($health.database -ne 'connected') { throw 'Backend did not become ready. See .tools/api.stderr.log.' }
}
Write-Output 'Backend and database ready: http://localhost:3000/api/healthz'
if ($BackendOnly) { return }
$adb = 'C:/AndroidSDK/platform-tools/adb.exe'
if (!(Test-Path -LiteralPath $adb)) { throw 'Android platform-tools were not found at C:/AndroidSDK.' }
$devices = & $adb devices
if (!($devices | Where-Object { $_ -match ('^' + [regex]::Escape($Device) + '\s') })) {
  if (!$Device.StartsWith('emulator-')) { throw 'Connect the selected Android device and authorize USB debugging.' }
  $emulatorArguments = @('-avd', $Avd, '-no-snapshot', '-memory', '2048')
  if ($Headless) { $emulatorArguments += @('-no-window', '-no-audio', '-no-boot-anim') }
  Start-Process -FilePath 'C:/AndroidSDK/emulator/emulator.exe' -ArgumentList $emulatorArguments -WindowStyle Hidden -RedirectStandardOutput (Join-Path $toolsDirectory 'emulator.stdout.log') -RedirectStandardError (Join-Path $toolsDirectory 'emulator.stderr.log')
}
Write-Output 'Waiting for Android to finish booting...'
$ErrorActionPreference = 'Continue'
$booted = $false
for ($attempt = 0; $attempt -lt 180; $attempt++) {
  $state = & $adb -s $Device shell getprop sys.boot_completed 2>$null
  if ($LASTEXITCODE -eq 0 -and "$state".Trim() -eq '1') { $booted = $true; break }
  Start-Sleep -Seconds 1
}
if (!$booted) { throw 'Android did not finish booting. Check .tools/emulator.stderr.log and retry.' }
& $adb -s $Device install -r -t $apk
if ($LASTEXITCODE -ne 0) { throw 'APK installation failed.' }
& $adb -s $Device shell am start -n com.example.petadoption/.MainActivity
if ($LASTEXITCODE -ne 0) { throw 'App launch failed.' }
Write-Output 'Local app launched. Demo login: demo.adopter@example.com / PetAdopt@123'
