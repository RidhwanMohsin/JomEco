$ErrorActionPreference = 'Stop'

$logDirectory = Join-Path $env:LOCALAPPDATA 'JomCharge'
$logPath = Join-Path $logDirectory 'station-sync.log'
New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null

$key = [Environment]::GetEnvironmentVariable('OPENCHARGEMAP_API_KEY', 'User')
if ([string]::IsNullOrWhiteSpace($key)) {
    "[$(Get-Date -Format o)] ERROR: OPENCHARGEMAP_API_KEY is missing." |
        Add-Content -Path $logPath
    exit 1
}

$env:OPENCHARGEMAP_API_KEY = $key

foreach ($name in @(
    'JOMCHARGE_DB_HOST',
    'JOMCHARGE_DB_NAME',
    'JOMCHARGE_SYNC_DB_USER',
    'JOMCHARGE_SYNC_DB_PASSWORD'
)) {
    $value = [Environment]::GetEnvironmentVariable($name, 'User')
    if ([string]::IsNullOrWhiteSpace($value)) {
        "[$(Get-Date -Format o)] ERROR: $name is missing." |
            Add-Content -Path $logPath
        exit 1
    }
    [Environment]::SetEnvironmentVariable($name, $value, 'Process')
}

$php = 'C:\xampp\php\php.exe'
$syncScript = Join-Path $PSScriptRoot 'sync_stations.php'

if (-not (Test-Path -LiteralPath $php)) {
    "[$(Get-Date -Format o)] ERROR: PHP was not found at $php." |
        Add-Content -Path $logPath
    exit 1
}

"[$(Get-Date -Format o)] Starting station sync." | Add-Content -Path $logPath
# Windows PowerShell 5.1 turns native stderr into errors under 'Stop', which
# would abort here before PHP's failure message reaches the log.
$ErrorActionPreference = 'Continue'
$output = & $php $syncScript 2>&1 | ForEach-Object { "$_" }
$exitCode = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
if ($output) {
    $output | Add-Content -Path $logPath
}
"[$(Get-Date -Format o)] Finished with exit code $exitCode." |
    Add-Content -Path $logPath
exit $exitCode
