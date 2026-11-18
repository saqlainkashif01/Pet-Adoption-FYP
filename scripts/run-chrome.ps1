param([string]$Drive = 'P', [int]$Port = 8080, [switch]$ServeOnly)
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ($Drive -notmatch '^[D-Z]$') { throw 'Choose a drive letter from D to Z.' }
$mapping = & subst.exe | Where-Object { $_.StartsWith("${Drive}:\:") }
if (Test-Path "${Drive}:/") {
  if (!$mapping -or !$mapping.EndsWith("=> $projectRoot")) {
    throw "$Drive`: is used by another location. Choose an unused -Drive letter."
  }
} else {
  & subst.exe "${Drive}:" $projectRoot
  if ($LASTEXITCODE -ne 0) { throw 'Could not map the project drive.' }
}
& (Join-Path $PSScriptRoot 'run-local.ps1') -BackendOnly
$flutter = "${Drive}:/.tools/flutter/bin/flutter.bat"
if (!(Test-Path -LiteralPath $flutter)) { throw 'Project-local Flutter SDK is missing.' }
Push-Location "${Drive}:/frontend"
try {
  & $flutter pub get
  if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency resolution failed.' }
  $device = if ($ServeOnly) { 'web-server' } else { 'chrome' }
  Write-Output "Starting Flutter for Chrome at http://localhost:$Port"
  & $flutter run -d $device --web-hostname=localhost "--web-port=$Port" --dart-define=API_BASE_URL=http://localhost:3000
  if ($LASTEXITCODE -ne 0) { throw 'Flutter browser launch failed. Review the error above.' }
} finally {
  Pop-Location
}
