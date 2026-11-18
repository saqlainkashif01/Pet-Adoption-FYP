param([ValidatePattern('^[D-Z]$')][string]$Drive = 'P', [switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
$shareRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$shareTools = Join-Path $shareRoot '.tools'
$shareStatePath = Join-Path $shareTools 'share-session.json'
$shareTunnelPidPath = Join-Path $shareTools 'share-tunnel.pid'
$shareTunnelLog = Join-Path $shareTools 'share-tunnel.stderr.log'
$shareBinary = Join-Path $shareTools 'cloudflared.exe'
if (!(Test-Path -LiteralPath $shareBinary)) { throw 'The project-local cloudflared.exe is missing.' }
& (Join-Path $PSScriptRoot 'run-local.ps1') -BackendOnly
if (!$SkipBuild) {
  if (Test-Path "${Drive}:/") {
    $shareMapping = & subst.exe | Where-Object { $_.StartsWith("${Drive}:\:") }
    if (!$shareMapping -or !$shareMapping.EndsWith("=> $shareRoot")) { throw "$Drive`: is occupied; choose another -Drive." }
  } else {
    & subst.exe "${Drive}:" $shareRoot
    if ($LASTEXITCODE -ne 0) { throw 'Could not map the project folder.' }
  }
  Push-Location "${Drive}:/frontend"
  try {
    $sharePreviousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    & "${Drive}:/.tools/flutter/bin/flutter.bat" build web --no-pub --no-wasm-dry-run --output=build/share-web --dart-define=API_BASE_URL=same-origin *> (Join-Path $shareTools 'share-build.log')
    $shareBuildExit = $LASTEXITCODE
    $ErrorActionPreference = $sharePreviousPreference
    if ($shareBuildExit -ne 0) { throw 'Shared browser build failed. See .tools/share-build.log.' }
  } finally { Pop-Location }
}
if (!(Test-Path -LiteralPath (Join-Path $shareRoot 'frontend/build/share-web/index.html'))) { throw 'The shared browser build is missing.' }

# Replace only processes whose recorded PID and command match this project.
$shareOwned = @()
if (Test-Path -LiteralPath $shareStatePath) {
  $shareOldState = Get-Content -LiteralPath $shareStatePath -Raw | ConvertFrom-Json
  $shareOwned += @{ Id = [int]$shareOldState.gatewayPid; Expected = (Join-Path $shareRoot 'scripts/share-server.cjs') }
}
if (Test-Path -LiteralPath $shareTunnelPidPath) {
  $shareOwned += @{ Id = [int](Get-Content -LiteralPath $shareTunnelPidPath -Raw).Trim(); Expected = $shareBinary }
}
foreach ($shareEntry in $shareOwned) {
  $shareProcess = Get-CimInstance Win32_Process -Filter "ProcessId=$($shareEntry.Id)"
  if ($shareProcess -and $shareProcess.CommandLine.Replace('\','/').Contains($shareEntry.Expected.Replace('\','/'))) {
    $shareStopped = Invoke-CimMethod -InputObject $shareProcess -MethodName Terminate
    if ($shareStopped.ReturnValue -ne 0) { throw 'Could not stop the previous project sharing process.' }
  }
}
if (Get-NetTCPConnection -State Listen -LocalPort 8090 -ErrorAction SilentlyContinue) { throw 'Port 8090 is occupied by another process.' }
$shareGateway = Join-Path $shareRoot 'scripts/share-server.cjs'
Start-Process -FilePath (Get-Command node).Source -ArgumentList ('"' + $shareGateway + '"') -WorkingDirectory $shareRoot -WindowStyle Hidden -RedirectStandardOutput (Join-Path $shareTools 'share-gateway.stdout.log') -RedirectStandardError (Join-Path $shareTools 'share-gateway.stderr.log') | Out-Null
for ($shareAttempt=0; $shareAttempt -lt 20; $shareAttempt++) {
  try {
    $shareReady = Invoke-WebRequest 'http://127.0.0.1:8090/share-login' -UseBasicParsing -TimeoutSec 2
    if ($shareReady.StatusCode -eq 200) { break }
  } catch {}
  Start-Sleep -Milliseconds 500
}
if (!$shareReady -or $shareReady.StatusCode -ne 200) { throw 'Sharing gateway did not start. See .tools/share-gateway.stderr.log.' }
$shareTunnel = Start-Process -FilePath $shareBinary -ArgumentList @('tunnel','--url','http://127.0.0.1:8090','--no-autoupdate','--protocol','http2') -WorkingDirectory $shareRoot -WindowStyle Hidden -RedirectStandardOutput (Join-Path $shareTools 'share-tunnel.stdout.log') -RedirectStandardError $shareTunnelLog -PassThru
Set-Content -LiteralPath $shareTunnelPidPath $shareTunnel.Id
$shareUrl = $null
for ($shareAttempt=0; $shareAttempt -lt 60; $shareAttempt++) {
  $shareLog = Get-Content -LiteralPath $shareTunnelLog -Raw -ErrorAction SilentlyContinue
  if ($shareLog -match 'https://[a-z0-9-]+\.trycloudflare\.com') { $shareUrl = $Matches[0]; break }
  if ($shareTunnel.HasExited) { throw 'The tunnel exited. See .tools/share-tunnel.stderr.log.' }
  Start-Sleep -Seconds 1
}
if (!$shareUrl) { throw 'The tunnel did not return a URL. See .tools/share-tunnel.stderr.log.' }
$shareState = Get-Content -LiteralPath $shareStatePath -Raw | ConvertFrom-Json
$shareState | Add-Member -NotePropertyName publicUrl -NotePropertyValue $shareUrl -Force
$shareState | ConvertTo-Json | Set-Content -LiteralPath $shareStatePath
Write-Output "URL: $shareUrl"
Write-Output "Sharing password: $($shareState.password)"
Write-Output 'Session duration: 8 hours. Keep this laptop awake, online, and the local API running.'
