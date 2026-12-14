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

$address = '127.0.0.1:8080'
$publicDirectory = Join-Path $PSScriptRoot 'public'
Write-Host "Serving the project API at http://localhost:8080/get_stations.php"
Write-Host 'Press Ctrl+C to stop the server.'

& $php -S $address -t $publicDirectory
if ($LASTEXITCODE -ne 0) {
    throw "The PHP development server exited with code $LASTEXITCODE."
}
