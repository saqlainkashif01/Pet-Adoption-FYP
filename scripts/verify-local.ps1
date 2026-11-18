param([ValidatePattern('^[D-Z]$')][string]$Drive = 'P')
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$artifactDirectory = Join-Path $projectRoot 'artifacts'
New-Item -ItemType Directory -Path $artifactDirectory -Force | Out-Null
$createdMapping = $false
if (Test-Path "${Drive}:/") {
  $mapping = & subst.exe | Where-Object { $_.StartsWith("${Drive}:\:") }
  if (!$mapping -or !$mapping.EndsWith("=> $projectRoot")) { throw "$Drive`: is occupied. Choose another -Drive." }
} else {
  & subst.exe "${Drive}:" $projectRoot
  if ($LASTEXITCODE -ne 0) { throw 'Could not map the project directory.' }
  $createdMapping = $true
}
function Invoke-LocalCheck([string]$Name, [scriptblock]$Command) {
  $log = Join-Path $artifactDirectory "local-readiness-$Name.log"
  $previousPreference = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try { & $Command *> $log; $checkExit = $LASTEXITCODE }
  finally { $ErrorActionPreference = $previousPreference }
  if ($checkExit -ne 0) { throw "$Name failed. See $log" }
  Write-Output "$Name passed. Log: $log"
}
try {
  & (Join-Path $PSScriptRoot 'run-local.ps1') -BackendOnly
  Push-Location (Join-Path $projectRoot 'backend')
  try {
    Invoke-LocalCheck 'backend-tests' { & npm.cmd test }
    Invoke-LocalCheck 'integration' { & npm.cmd run test:integration }
  } finally { Pop-Location }
  Push-Location "${Drive}:/frontend"
  try {
    $flutter = "${Drive}:/.tools/flutter/bin/flutter.bat"
    Invoke-LocalCheck 'flutter-tests' { & $flutter test --no-pub }
    Invoke-LocalCheck 'analysis' { & $flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings }
  } finally { Pop-Location }
  Write-Output 'Local automated checks passed. External providers and full device journeys still require testing.'
} finally {
  if ($createdMapping) { & subst.exe "${Drive}:" /d }
}
