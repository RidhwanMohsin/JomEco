# Runs the JomEco web app on port 8686.
#   .\run_web.ps1          opens it in Chrome on this PC
#   .\run_web.ps1 -Phone   serves it to phones on the same Wi-Fi and prints the link
#                          (start the API with .\backend\run_api_server.ps1 -Phone)
#
# Port 8080 belongs to the PHP API; never serve the Flutter web app there, or
# the app gets HTML back instead of data and shows "no connection".
param([switch] $Phone)
$ErrorActionPreference = 'Stop'

$api = Get-NetTCPConnection -State Listen -LocalPort 8080 -ErrorAction SilentlyContinue |
    Select-Object -First 1
if (-not $api) {
    Write-Warning 'The API is not running. Start it first in another window: .\backend\run_api_server.ps1'
} elseif ($Phone -and $api.LocalAddress -eq '127.0.0.1') {
    Write-Warning 'The API only accepts this PC. Restart it with: .\backend\run_api_server.ps1 -Phone'
}

Set-Location $PSScriptRoot
if ($Phone) {
    . (Join-Path $PSScriptRoot 'backend\lan_address.ps1')
    $lan = Get-JomEcoLanAddress
    Write-Host ''
    Write-Host "Open this on your phone (same Wi-Fi):  http://${lan}:8686" -ForegroundColor Green
    Write-Host 'The first load takes a minute while the app builds.'
    Write-Host ''
    flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8686 `
        "--dart-define=API_ENDPOINT=http://${lan}:8080/get_stations.php"
} else {
    flutter run -d chrome --web-port 8686 `
        '--dart-define=API_ENDPOINT=http://localhost:8080/get_stations.php'
}
