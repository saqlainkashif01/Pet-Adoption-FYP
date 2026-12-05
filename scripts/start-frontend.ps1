param(
  [string]$Device = '',
  [string]$ApiBaseUrl = 'http://localhost:3000',
  [string]$FlutterPath = (Join-Path $PSScriptRoot '../.tools/flutter/bin/flutter.bat')
)
$ErrorActionPreference = 'Stop'
$env:ANDROID_HOME = 'C:/AndroidSDK'
$localJava = Get-ChildItem (Join-Path $PSScriptRoot '../.tools/java') -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
if ($localJava) { $env:JAVA_HOME = $localJava.FullName }
if (!(Test-Path -LiteralPath $FlutterPath)) {
  $FlutterPath = (Get-Command flutter -ErrorAction Stop).Source
}
Push-Location (Join-Path $PSScriptRoot '../frontend')
try {
  $runArguments = @('run', "--dart-define=API_BASE_URL=$ApiBaseUrl")
  if ($Device) { $runArguments += @('-d', $Device) }
  & $FlutterPath @runArguments
} finally { Pop-Location }
