# Starts DarBikhir in the right order: Docker, PostgreSQL, Keycloak, Ollama, backend, then the app.
#
#   .\start.cmd                 app on the phone plugged in with a cable, else in Chrome
#   .\start.cmd -App web        app in Chrome
#   .\start.cmd -App none       servers only
#
# Everything that is already running is kept as it is.
param(
    [ValidateSet('auto', 'phone', 'web', 'none')] [string] $App = 'auto'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

function Write-Step([string] $Text) { Write-Host "==> $Text" -ForegroundColor Cyan }

function Test-Url([string] $Url) {
    try { (Invoke-WebRequest $Url -UseBasicParsing -TimeoutSec 5).StatusCode -eq 200 } catch { $false }
}

function Test-Docker {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & docker info --format '{{.ServerVersion}}' *> $null } finally { $ErrorActionPreference = $previous }
    $LASTEXITCODE -eq 0
}

function Wait-Until([scriptblock] $Condition, [int] $Seconds, [string] $Failure) {
    $limit = (Get-Date).AddSeconds($Seconds)
    while (-not (& $Condition)) {
        if ((Get-Date) -gt $limit) { throw $Failure }
        Start-Sleep -Seconds 2
    }
}

# 1. Docker
if (-not (Test-Docker)) {
    Write-Step 'Starting Docker Desktop'
    $docker = Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'
    if (-not (Test-Path $docker)) { throw 'Docker Desktop is not installed.' }
    Start-Process $docker
    Wait-Until { Test-Docker } 180 'Docker Desktop did not start within 3 minutes. Open it to see why.'
}

# 2. PostgreSQL and Keycloak
Write-Step 'Starting PostgreSQL, Keycloak and Mailpit'
& (Join-Path $PSScriptRoot 'keycloak-to-postgres.ps1')
$ErrorActionPreference = 'Continue' # Docker writes its progress on the error stream.
& docker compose up -d --wait --wait-timeout 240
$isUp = $LASTEXITCODE -eq 0
$ErrorActionPreference = 'Stop'
if (-not $isUp) { throw 'A container did not start. To see why: docker compose logs keycloak postgres' }
$issuer = 'http://localhost:8080/realms/darbikhir'
if (-not (Test-Url "$issuer/.well-known/openid-configuration")) { throw "Keycloak runs but $issuer does not answer." }

# 3. Model of the assistant. Without it, everything else works and the chat says that it is unavailable.
$ollama = Join-Path $env:LOCALAPPDATA 'Programs\Ollama\ollama.exe'
if (-not (Test-Path $ollama)) {
    Write-Step 'Ollama is not installed: the assistant will be unavailable (see README, section 5)'
}
elseif (-not (Test-Url 'http://127.0.0.1:11434/api/version')) {
    Write-Step 'Starting Ollama for the assistant'
    Start-Process $ollama -ArgumentList 'serve' -WindowStyle Hidden
}

# 4. Backend
$health = 'http://localhost:8081/actuator/health'
if (Test-Url $health) {
    Write-Step 'The backend is already running'
}
else {
    Write-Step 'Starting the backend in its own window (close it to stop the backend)'
    if (-not $env:STORAGE_ROOT) { $env:STORAGE_ROOT = Join-Path $root 'storage' }
    Start-Process cmd.exe -ArgumentList '/k', 'title DarBikhir backend && .\mvnw.cmd spring-boot:run' `
        -WorkingDirectory (Join-Path $root 'Darbikhir')
    Wait-Until { Test-Url $health } 240 'The backend did not start within 4 minutes. Its window shows why.'
}
Write-Step 'Servers ready: http://localhost:8080 (Keycloak) and http://localhost:8081 (backend)'
if ($App -eq 'none') { return }

# 5. App
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
$phone = $null
if ($App -ne 'web' -and (Test-Path $adb)) {
    $phone = & $adb devices | Select-String '^(\S+)\s+device$' |
        ForEach-Object { $_.Matches[0].Groups[1].Value } | Select-Object -First 1
}
if ($App -eq 'phone' -and -not $phone) { throw 'No phone found. Plug it in and allow USB debugging on its screen.' }

Set-Location (Join-Path $root 'DarBikhir-front')
$ErrorActionPreference = 'Continue'
if (-not $phone) {
    Write-Step 'Starting the app in Chrome'
    & flutter run -d chrome --web-port 5000 --dart-define=API_BASE_URL=http://localhost:8081
    return
}

Write-Step "Starting the app on the phone $phone"
$tunnel = Start-Job -FilePath (Join-Path $PSScriptRoot 'phone-tunnel.ps1') -ArgumentList $phone
try {
    & flutter run -d $phone --dart-define=API_BASE_URL=http://localhost:8081
}
finally {
    Stop-Job $tunnel
    Remove-Job $tunnel -Force
}
