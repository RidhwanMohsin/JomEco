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
        Write-Host "The API is already running on port 8080 (process $($busy.OwningProcess))."
        return
    }
    throw ("Port 8080 is used by '$ownerName' (process $($busy.OwningProcess)), so the API cannot start. " +
        "The app needs port 8080 for the API. If that is a Flutter web server, stop it and run " +
        ".\run_web.ps1 instead, which uses port 8686.")
}

$address = '127.0.0.1:8080'
$publicDirectory = Join-Path $PSScriptRoot 'public'
Write-Host "Serving the project API at http://localhost:8080/get_stations.php"
Write-Host 'Press Ctrl+C to stop the server.'

& $php -S $address -t $publicDirectory
if ($LASTEXITCODE -ne 0) {
    throw "The PHP development server exited with code $LASTEXITCODE."
}
