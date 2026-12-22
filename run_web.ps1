# Runs the JomEco web app in Chrome on port 8686.
# Port 8080 belongs to the PHP API (backend\run_api_server.ps1); never serve
# the Flutter web app there, or the app gets HTML back instead of data and
# shows "no connection". 8686 is also the origin the API allows
# (JOMCHARGE_ALLOWED_ORIGIN).
$ErrorActionPreference = 'Stop'

$api = Get-NetTCPConnection -State Listen -LocalPort 8080 -ErrorAction SilentlyContinue |
    Select-Object -First 1
if (-not $api) {
    Write-Warning 'The API is not running. Start it first in another window: .\backend\run_api_server.ps1'
}

Set-Location $PSScriptRoot
flutter run -d chrome --web-port=8686
