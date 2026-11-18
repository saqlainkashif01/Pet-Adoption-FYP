param([ValidateRange(1024,65535)][int]$Port = 3307)
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$configuredEnvironment = Join-Path $projectRoot 'backend/.env'
if ((Test-Path -LiteralPath $configuredEnvironment) -and
    ((Get-Content -LiteralPath $configuredEnvironment -Raw) -match '(?m)^DB_SERVER_MODE=existing\s*$')) {
  & node (Join-Path $projectRoot 'backend/scripts/setup-db.js')
  if ($LASTEXITCODE -ne 0) { throw 'Configured MySQL server setup failed. Check backend/.env and ensure MySQL80 is running.' }
  Write-Output 'Using the existing MySQL server configured in backend/.env.'
  return
}
$toolsDirectory = Join-Path $projectRoot '.tools'
$dataDirectory = Join-Path $toolsDirectory 'mysql-data'
$stateFile = Join-Path $toolsDirectory 'mysql-local-state.json'
$markerFile = Join-Path $toolsDirectory 'mysql-initialized'
$secureMarker = Join-Path $toolsDirectory 'mysql-secured'
$initSqlFile = Join-Path $toolsDirectory 'mysql-init.sql'
$pidFile = Join-Path $toolsDirectory 'mysql-local.pid'
$mysqlServer = 'C:/Program Files/MySQL/MySQL Server 8.0/bin/mysqld.exe'
if (!(Test-Path -LiteralPath $mysqlServer)) { throw 'MySQL Server 8.0 binary was not found. Update mysqlServer in this script for your installation.' }
New-Item -ItemType Directory -Path $toolsDirectory -Force | Out-Null
function New-DatabasePassword {
  $bytes = New-Object byte[] 32
  $generator = [Security.Cryptography.RandomNumberGenerator]::Create()
  try { $generator.GetBytes($bytes) } finally { $generator.Dispose() }
  return ([BitConverter]::ToString($bytes)).Replace('-', '').ToLowerInvariant()
}
if (Test-Path -LiteralPath $stateFile) {
  $state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
} else {
  $state = [pscustomobject]@{ database = 'pet_adoption_local'; user = 'pet_adoption_app'; password = (New-DatabasePassword); rootPassword = (New-DatabasePassword) }
  $state | ConvertTo-Json | Set-Content -LiteralPath $stateFile
}
$environmentFile = Join-Path $projectRoot 'backend/.env'
$state | Add-Member -NotePropertyName port -NotePropertyValue $Port -Force
$state | ConvertTo-Json | Set-Content -LiteralPath $stateFile
$originalEnvironment = Join-Path $toolsDirectory 'backend.env.original'
if (!(Test-Path -LiteralPath $originalEnvironment) -and (Test-Path -LiteralPath $environmentFile)) {
  Copy-Item -LiteralPath $environmentFile -Destination $originalEnvironment
}
if (!(Test-Path -LiteralPath $environmentFile)) {
  Copy-Item -LiteralPath (Join-Path $projectRoot 'backend/.env.example') -Destination $environmentFile
}
$environmentText = Get-Content -LiteralPath $environmentFile -Raw
$configuration = @{ DB_HOST = '127.0.0.1'; DB_PORT = "$Port"; DB_USER = $state.user; DB_PASS = $state.password; MYSQL_DB = $state.database }
foreach ($key in $configuration.Keys) {
  $pattern = '(?m)^' + [regex]::Escape($key) + '=.*$'
  $replacement = "$key=$($configuration[$key])"
  if ([regex]::IsMatch($environmentText, $pattern)) { $environmentText = [regex]::Replace($environmentText, $pattern, $replacement) }
  else { $environmentText += "`r`n$replacement" }
}
Set-Content -LiteralPath $environmentFile -Value $environmentText
$listener = Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue
$alreadyRunning = $false
if ($listener) {
  if (!(Test-Path -LiteralPath $pidFile)) { throw "Port $Port is in use by another server. Choose another -Port." }
  $expectedProcessId = [int](Get-Content -LiteralPath $pidFile -Raw).Trim()
  if (@($listener.OwningProcess) -notcontains $expectedProcessId) { throw "Port $Port is in use by another server." }
  $alreadyRunning = $true
}
if (!$alreadyRunning) {
  if (!(Test-Path -LiteralPath $markerFile)) {
    if ((Test-Path -LiteralPath $dataDirectory) -and @(Get-ChildItem -LiteralPath $dataDirectory -Force).Count -gt 0) {
      throw 'The private data folder contains an incomplete initialization. It was preserved for inspection.'
    }
    New-Item -ItemType Directory -Path $dataDirectory -Force | Out-Null
    $initializeArguments = @('--no-defaults', '--initialize-insecure', ('--datadir="' + $dataDirectory + '"'), '--innodb-buffer-pool-size=32M', '--performance-schema=OFF', ('--log-error="' + (Join-Path $toolsDirectory 'mysql-initialize.log') + '"'))
    $initializeProcess = Start-Process -FilePath $mysqlServer -ArgumentList $initializeArguments -WindowStyle Hidden -Wait -PassThru
    if ($initializeProcess.ExitCode -ne 0) { throw 'Private database initialization failed. See .tools/mysql-initialize.log.' }
    Set-Content -LiteralPath $markerFile -Value 'initialized'
  }
  $serverArguments = @('--no-defaults', ('--datadir="' + $dataDirectory + '"'), "--port=$Port", '--bind-address=127.0.0.1', '--mysqlx=OFF', '--innodb-buffer-pool-size=32M', '--performance-schema=OFF', '--max-connections=30', ('--pid-file="' + $pidFile + '"'), ('--log-error="' + (Join-Path $toolsDirectory 'mysql-local.log') + '"'))
  if (!(Test-Path -LiteralPath $secureMarker)) {
    @(
      "ALTER USER 'root'@'localhost' IDENTIFIED BY '$($state.rootPassword)';",
      "CREATE DATABASE IF NOT EXISTS $($state.database);",
      "CREATE USER IF NOT EXISTS '$($state.user)'@'localhost' IDENTIFIED BY '$($state.password)';",
      "GRANT ALL PRIVILEGES ON $($state.database).* TO '$($state.user)'@'localhost';"
    ) | Set-Content -LiteralPath $initSqlFile -Encoding ASCII
    $serverArguments += ('--init-file="' + $initSqlFile + '"')
  }
  $databaseProcess = Start-Process -FilePath $mysqlServer -ArgumentList $serverArguments -WindowStyle Hidden -PassThru
  $ready = $false
  for ($attempt = 0; $attempt -lt 40; $attempt++) {
    $client = New-Object Net.Sockets.TcpClient
    try { $ready = $client.ConnectAsync('127.0.0.1', $Port).Wait(500) -and $client.Connected } catch {} finally { $client.Dispose() }
    if ($ready) { break }
    if ($databaseProcess.HasExited) { throw 'Private database server exited. See .tools/mysql-local.log.' }
    Start-Sleep -Milliseconds 500
  }
  if (!$ready) { throw 'Private database is still starting. Rerun this script after checking its log.' }
}
Push-Location (Join-Path $projectRoot 'backend')
try {
  $ErrorActionPreference = 'Continue'
  & node scripts/setup-db.js
  $setupExitCode = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  if ($setupExitCode -ne 0) { throw 'Database schema setup failed.' }
} finally { Pop-Location }
Set-Content -LiteralPath $secureMarker -Value 'secured'
if (Test-Path -LiteralPath $initSqlFile) { Remove-Item -LiteralPath $initSqlFile }
Write-Output "Project database is ready at 127.0.0.1:$Port / $($state.database)."
