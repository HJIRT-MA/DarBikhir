# Keeps the tunnel open between a phone plugged in with a cable and the servers of this computer.
# On the phone, "localhost" is the phone itself: without the tunnel it reaches neither Keycloak nor the backend.
# Android closes the tunnel each time the cable is unplugged, so it is checked every 2 seconds.
# start.cmd runs this script by itself. It can also run alone, for example with an app started from an IDE.
param([string] $Phone)
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
$ports = 8080, 8081
$wasOpen = $null

while ($true) {
    $target = $Phone
    if (-not $target) {
        $target = & $adb devices 2>$null | Select-String '^(\S+)\s+device$' |
            ForEach-Object { $_.Matches[0].Groups[1].Value } | Select-Object -First 1
    }
    $isOpen = $false
    if ($target) {
        $list = (& $adb -s $target reverse --list 2>$null) -join "`n"
        if ($LASTEXITCODE -eq 0) {
            $isOpen = $true
            foreach ($port in $ports) {
                if ($list -notmatch "tcp:$port tcp:$port") {
                    & $adb -s $target reverse "tcp:$port" "tcp:$port" *> $null
                    if ($LASTEXITCODE -ne 0) { $isOpen = $false }
                }
            }
        }
    }
    if ($isOpen -ne $wasOpen) {
        $text = if ($isOpen) { 'open' } else { 'closed: plug in the phone' }
        Write-Output "$(Get-Date -Format 'HH:mm:ss') tunnel $text"
        $wasOpen = $isOpen
    }
    Start-Sleep -Seconds 2
}
