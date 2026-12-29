# Moves the accounts of Keycloak from its old embedded database to PostgreSQL.
# Users keep their id, password and roles. The old Docker volume is only read, never changed.
# start.cmd runs this script by itself when it is needed; running it twice does nothing.
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

function Invoke-Docker {
    # No declared parameter: PowerShell would take "-v" for itself.
    # Docker writes its progress on the error stream: only the exit code matters.
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { $output = & docker @args 2>&1 | ForEach-Object { "$_" } }
    finally { $ErrorActionPreference = $previous }
    if ($LASTEXITCODE -ne 0) {
        throw "docker $($args[0]) $($args[1]) failed:`n$(($output | Select-Object -Last 15) -join "`n")"
    }
    $output
}

$config = (& docker compose config --format json) -join "`n" | ConvertFrom-Json
$project = $config.name
$settings = $config.services.keycloak.environment
$image = $config.services.keycloak.image
$tools = $config.services.postgres.image
$dbName = ($settings.KC_DB_URL -split '/')[-1]
$dbAdmin = $config.services.postgres.environment.POSTGRES_USER
$oldVolume = "${project}_darbikhir_kc_data"
$copy = "${project}_keycloak_migration"

if (-not (Invoke-Docker volume ls -q --filter "name=^$oldVolume$")) {
    Write-Host 'Keycloak: no old database, nothing to move.'
    return
}

Invoke-Docker compose up -d --wait postgres | Out-Null
Invoke-Docker compose run --rm keycloak-db-init | Out-Null

function Get-Scalar([string] $Sql) {
    "$(Invoke-Docker exec darbikhir-postgres psql -U $dbAdmin -d $dbName -tAc $Sql | Select-Object -Last 1)".Trim()
}

$mark = 'moved from the embedded database'
if ((Get-Scalar "SELECT shobj_description(oid, 'pg_database') FROM pg_database WHERE datname = '$dbName'") -eq $mark) {
    Write-Host 'Keycloak: already in PostgreSQL, nothing to move.'
    return
}
$isStarted = (Get-Scalar "SELECT to_regclass('public.realm') IS NOT NULL") -eq 't'
if ($isStarted) {
    $members = Get-Scalar "SELECT count(*) FROM user_entity u JOIN realm r ON r.id = u.realm_id WHERE r.name <> 'master'"
    if ([int]$members -gt 0) {
        Write-Warning "Keycloak: PostgreSQL already holds $members accounts, so the old volume $oldVolume was not moved."
        return
    }
}

Write-Host 'Keycloak: moving the accounts to PostgreSQL (about one minute)...'
if (Invoke-Docker ps -aq --filter 'name=^darbikhir-keycloak$') { Invoke-Docker stop darbikhir-keycloak | Out-Null }
if ($isStarted) {
    # Keycloak was started before the move: this database has no member, only the default realm.
    Invoke-Docker exec darbikhir-postgres dropdb -U $dbAdmin --force $dbName | Out-Null
    Invoke-Docker compose run --rm keycloak-db-init | Out-Null
}

$folder = Join-Path (Get-Location) ('backups\keycloak-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force $folder | Out-Null
Invoke-Docker run --rm -v "${oldVolume}:/data:ro" -v "${folder}:/backup" $tools tar czf /backup/keycloak-data.tgz -C /data . | Out-Null
Write-Host "Backup: $folder"

$failed = $true
try {
    Invoke-Docker volume create $copy | Out-Null
    Invoke-Docker run --rm -v "${copy}:/data" -v "${folder}:/backup:ro" $tools tar xzf /backup/keycloak-data.tgz -C /data | Out-Null
    Invoke-Docker run --rm -e KC_DB=dev-file -v "${copy}:/opt/keycloak/data" $image export --dir /opt/keycloak/data/export --users realm_file | Out-Null
    # Passed by name: the password is never written on the command line.
    $env:KC_DB_PASSWORD = $settings.KC_DB_PASSWORD
    Invoke-Docker run --rm --network "${project}_default" -e KC_DB=postgres -e "KC_DB_URL=$($settings.KC_DB_URL)" -e "KC_DB_USERNAME=$($settings.KC_DB_USERNAME)" -e KC_DB_PASSWORD -v "${copy}:/opt/keycloak/data" $image import --dir /opt/keycloak/data/export | Out-Null

    $expected = 0
    foreach ($file in (Invoke-Docker run --rm -v "${copy}:/data:ro" $tools ls /data/export)) {
        $json = (Invoke-Docker run --rm -v "${copy}:/data:ro" $tools cat "/data/export/$file") -join "`n" | ConvertFrom-Json
        if ($json.users) { $expected += @($json.users).Count }
    }
    $moved = [int](Get-Scalar 'SELECT count(*) FROM user_entity')
    if ($moved -ne $expected) { throw "Keycloak: $expected accounts exported but $moved imported." }
    Invoke-Docker exec darbikhir-postgres psql -U $dbAdmin -d postgres -qc "COMMENT ON DATABASE $dbName IS '$mark'" | Out-Null
    $failed = $false
    Write-Host "Keycloak: $moved accounts moved. The old volume $oldVolume was kept."
}
finally {
    Remove-Item Env:KC_DB_PASSWORD -ErrorAction SilentlyContinue
    # The copy holds password hashes: it never stays behind.
    try { Invoke-Docker volume rm $copy | Out-Null } catch { Write-Warning "Remove the volume $copy by hand." }
    if ($failed) {
        # An incomplete database would look like a finished move at the next start.
        Invoke-Docker exec darbikhir-postgres dropdb -U $dbAdmin --if-exists --force $dbName | Out-Null
        Write-Warning "The move failed: the new database was removed, the old data is intact ($oldVolume and $folder)."
    }
}
