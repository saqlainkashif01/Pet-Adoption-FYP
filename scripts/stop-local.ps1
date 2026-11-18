param([switch]$Emulator)
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$pidFile = Join-Path $projectRoot '.tools/api-local.pid'
if (Test-Path -LiteralPath $pidFile) {
  $apiProcessId = [int](Get-Content -LiteralPath $pidFile -Raw).Trim()
  $processInfo = Get-CimInstance Win32_Process -Filter "ProcessId=$apiProcessId"
  $expectedScript = Join-Path $projectRoot 'backend/app.js'
  if ($processInfo -and $processInfo.CommandLine.IndexOf($expectedScript, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
    Stop-Process -Id $apiProcessId
  }
}
& node (Join-Path $projectRoot 'backend/scripts/stop-local-db.js')
if ($Emulator) { & C:/AndroidSDK/platform-tools/adb.exe -s emulator-5554 emu kill }
