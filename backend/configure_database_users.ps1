$ErrorActionPreference = 'Stop'

$mysql = 'C:\xampp\mysql\bin\mysql.exe'
if (-not (Test-Path -LiteralPath $mysql)) {
    throw "MySQL client was not found at $mysql."
}

function New-DatabasePassword {
    $bytes = New-Object byte[] 32
    $generator = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $generator.GetBytes($bytes)
    } finally {
        $generator.Dispose()
    }
    return [Convert]::ToBase64String($bytes).TrimEnd('=')
}

$apiPassword = New-DatabasePassword
$syncPassword = New-DatabasePassword
$sql = @"
CREATE USER IF NOT EXISTS 'jomcharge_api'@'127.0.0.1' IDENTIFIED BY '$apiPassword';
ALTER USER 'jomcharge_api'@'127.0.0.1' IDENTIFIED BY '$apiPassword';
GRANT SELECT (id, name, latitude, longitude, status, status_override)
    ON jomcharge_db.stations TO 'jomcharge_api'@'127.0.0.1';

CREATE USER IF NOT EXISTS 'jomcharge_sync'@'127.0.0.1' IDENTIFIED BY '$syncPassword';
ALTER USER 'jomcharge_sync'@'127.0.0.1' IDENTIFIED BY '$syncPassword';
GRANT SELECT (ocm_id, name, latitude, longitude, status),
      INSERT (ocm_id, name, latitude, longitude, status),
      UPDATE (ocm_id, name, latitude, longitude, status)
    ON jomcharge_db.stations TO 'jomcharge_sync'@'127.0.0.1';
"@

$sql | & $mysql --protocol=TCP --host=127.0.0.1 --user=root --batch
if ($LASTEXITCODE -ne 0) {
    throw 'Could not create the JomCharge database users. Check that XAMPP MySQL is running and root access works.'
}

$userVariables = @{
    JOMCHARGE_DB_HOST = '127.0.0.1'
    JOMCHARGE_DB_NAME = 'jomcharge_db'
    JOMCHARGE_DB_USER = 'jomcharge_api'
    JOMCHARGE_DB_PASSWORD = $apiPassword
    JOMCHARGE_SYNC_DB_USER = 'jomcharge_sync'
    JOMCHARGE_SYNC_DB_PASSWORD = $syncPassword
}

foreach ($entry in $userVariables.GetEnumerator()) {
    New-ItemProperty `
        -Path 'HKCU:\Environment' `
        -Name $entry.Key `
        -Value $entry.Value `
        -PropertyType ExpandString `
        -Force | Out-Null
}

Write-Host 'Created separate API and sync database accounts.'
Write-Host 'Credentials are stored in your Windows user environment, not in the project.'
Write-Host 'Restart the API server before using it.'
