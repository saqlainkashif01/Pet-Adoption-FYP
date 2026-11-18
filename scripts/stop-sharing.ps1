$ErrorActionPreference = 'Stop'
$shareProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$shareStatePath = Join-Path $shareProjectRoot '.tools/share-session.json'
$shareTunnelPidPath = Join-Path $shareProjectRoot '.tools/share-tunnel.pid'
$shareProcesses = @()
if (Test-Path -LiteralPath $shareStatePath) {
  $shareState = Get-Content -LiteralPath $shareStatePath -Raw | ConvertFrom-Json
  $shareProcesses += @{ Id = [int]$shareState.gatewayPid; Expected = (Join-Path $shareProjectRoot 'scripts/share-server.cjs') }
}
if (Test-Path -LiteralPath $shareTunnelPidPath) {
  $shareProcesses += @{ Id = [int](Get-Content -LiteralPath $shareTunnelPidPath -Raw).Trim(); Expected = (Join-Path $shareProjectRoot '.tools/cloudflared.exe') }
}
foreach ($shareEntry in $shareProcesses) {
  $shareProcess = Get-CimInstance Win32_Process -Filter "ProcessId = $($shareEntry.Id)"
  if ($shareProcess -and $shareProcess.CommandLine.Replace('\','/').Contains($shareEntry.Expected.Replace('\','/'))) {
    $shareStopped = Invoke-CimMethod -InputObject $shareProcess -MethodName Terminate
    if ($shareStopped.ReturnValue -ne 0) { throw 'Could not stop the project sharing process.' }
  }
}
Write-Output 'Temporary sharing stopped. The local backend and database were left running.'
