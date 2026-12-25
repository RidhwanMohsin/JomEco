# Starts the JomEco API on port 8080.
#   .\backend\run_api_server.ps1          this PC and the Android emulator only
#   .\backend\run_api_server.ps1 -Phone   also phones on the same Wi-Fi
param([switch] $Phone)
$ErrorActionPreference = 'Stop'

foreach ($name in @(
    'JOMCHARGE_DB_HOST',
    'JOMCHARGE_DB_NAME',
    'JOMCHARGE_DB_USER',
    'JOMCHARGE_DB_PASSWORD',
    'JOMCHARGE_ALLOWED_ORIGIN'
)) {
    if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($name, 'Process'))) {
        $value = [Environment]::GetEnvironmentVariable($name, 'User')
        if (-not [string]::IsNullOrWhiteSpace($value)) {
            [Environment]::SetEnvironmentVariable($name, $value, 'Process')
        }
    }
}

# Let the web app from .\run_web.ps1 (port 8686) call the API when nothing
# else is configured, so a fresh setup works in Chrome without extra steps.
if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable('JOMCHARGE_ALLOWED_ORIGIN', 'Process'))) {
    [Environment]::SetEnvironmentVariable('JOMCHARGE_ALLOWED_ORIGIN', 'http://localhost:8686', 'Process')
}

$required = @('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD')
$missing = @($required | Where-Object {
    [string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($_, 'Process'))
})
if ($missing.Count -gt 0) {
    throw "Database credentials are missing. Run .\backend\configure_database_users.ps1 first."
}

$php = 'C:\xampp\php\php.exe'
if (-not (Test-Path $php)) {
    throw "PHP was not found at $php."
}

$busy = Get-NetTCPConnection -State Listen -LocalPort 8080 -ErrorAction SilentlyContinue |
    Select-Object -First 1
if ($busy) {
    $owner = Get-Process -Id $busy.OwningProcess -ErrorAction SilentlyContinue
    $ownerName = if ($owner) { $owner.ProcessName } else { 'unknown' }
    if ($ownerName -eq 'php') {
        if ($Phone -and $busy.LocalAddress -eq '127.0.0.1') {
            throw ("The API is already running (process $($busy.OwningProcess)) but only for this PC. " +
                'Stop it with Ctrl+C in its window, then run .\backend\run_api_server.ps1 -Phone')
        }
        Write-Host "The API is already running on port 8080 (process $($busy.OwningProcess))."
        return
    }
    throw ("Port 8080 is used by '$ownerName' (process $($busy.OwningProcess)), so the API cannot start. " +
        "The app needs port 8080 for the API. If that is a Flutter web server, stop it and run " +
        ".\run_web.ps1 instead, which uses port 8686.")
}

$address = '127.0.0.1:8080'
if ($Phone) {
    . (Join-Path $PSScriptRoot 'lan_address.ps1')
    $lan = Get-JomEcoLanAddress
    $address = '0.0.0.0:8080'
    # Let the phone's browser call the API as well as Chrome on this PC.
    $origins = @(
        ([Environment]::GetEnvironmentVariable('JOMCHARGE_ALLOWED_ORIGIN', 'Process') -split ',') +
        "http://${lan}:8686" | ForEach-Object { $_.Trim() } | Where-Object { $_ } | Select-Object -Unique
    )
    [Environment]::SetEnvironmentVariable('JOMCHARGE_ALLOWED_ORIGIN', ($origins -join ','), 'Process')
    Write-Host "Phone mode: the API is also reachable at http://${lan}:8080 on this Wi-Fi."
}
$publicDirectory = Join-Path $PSScriptRoot 'public'
Write-Host "Serving the project API at http://localhost:8080/get_stations.php"
Write-Host 'Press Ctrl+C to stop the server.'

& $php -S $address -t $publicDirectory
if ($LASTEXITCODE -ne 0) {
    throw "The PHP development server exited with code $LASTEXITCODE."
}
