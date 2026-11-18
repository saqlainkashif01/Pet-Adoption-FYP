param([string]$Drive = 'P', [string]$ApiBaseUrl = '', [string]$StripePublishableKey = '', [switch]$Offline)
$ErrorActionPreference = 'Stop'
if ($Drive -notmatch '^[D-Z]$') { throw 'Choose a single drive letter from D to Z.' }
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$driveRoot = "${Drive}:/"
$mapping = & subst.exe | Where-Object { $_.StartsWith("${Drive}:\:") }
if (Test-Path $driveRoot) {
  if (!$mapping -or !$mapping.EndsWith("=> $projectRoot")) {
    throw "$Drive`: is already in use by another location. Choose -Drive with an unused drive letter."
  }
} else {
  & subst.exe "${Drive}:" $projectRoot
  if ($LASTEXITCODE -ne 0) { throw 'Could not map project drive.' }
}
$javaDirectory = Get-ChildItem (Join-Path $driveRoot '.tools/java') -Directory | Select-Object -First 1
if (!$javaDirectory) { throw 'Install Java 17 under .tools/java before building.' }
$env:JAVA_HOME = $javaDirectory.FullName
if (!$env:ANDROID_HOME) { $env:ANDROID_HOME = 'C:/AndroidSDK' }
$env:DEBUG = ''
@("flutter.sdk=${Drive}:/.tools/flutter", "sdk.dir=$($env:ANDROID_HOME.Replace('\', '/'))") |
  Set-Content (Join-Path $driveRoot 'frontend/android/local.properties')
if (Test-Path (Join-Path $driveRoot '.tools/android-ndk-r28c/source.properties')) {
  "ndk.dir=${Drive}:/.tools/android-ndk-r28c" |
    Add-Content (Join-Path $driveRoot 'frontend/android/local.properties')
}
Push-Location (Join-Path $driveRoot 'frontend/android')
try {
  $ErrorActionPreference = 'Continue'
  $gradleArguments = @('assembleDebug', '-Ptarget-platform=android-arm64,android-x64', '--console=plain', '--info', '-Dorg.gradle.internal.http.connectionTimeout=30000', '-Dorg.gradle.internal.http.socketTimeout=30000')
  if ($Offline) { $gradleArguments += '--offline' }
  $encodedDefines = @()
  if ($ApiBaseUrl) { $encodedDefines += [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("API_BASE_URL=$ApiBaseUrl")) }
  if ($StripePublishableKey) { $encodedDefines += [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("STRIPE_PUBLISHABLE_KEY=$StripePublishableKey")) }
  if ($encodedDefines.Count) { $gradleArguments += "-Pdart-defines=$($encodedDefines -join ',')" }
  & .\gradlew.bat @gradleArguments
  $gradleExitCode = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  if ($gradleExitCode -ne 0) { throw 'Android build failed. See Gradle output.' }
} finally { Pop-Location }
