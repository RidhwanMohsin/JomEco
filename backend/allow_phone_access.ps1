#Requires -RunAsAdministrator
# One-time setup so a phone on your home Wi-Fi can open JomEco from this PC.
# Run it in an Administrator PowerShell. Safe to run again.
#
#   1. Marks the current Wi-Fi network as Private (only do this on a network
#      you trust, such as your home Wi-Fi).
#   2. Allows ports 8080 (API) and 8686 (web app) in from devices on the same
#      local network only, on Private networks only.
#
# To undo: Remove-NetFirewallRule -DisplayName 'JomEco phone access'
param([string] $NetworkName)
$ErrorActionPreference = 'Stop'

$profiles = Get-NetConnectionProfile | Where-Object { $_.InterfaceAlias -like 'Wi-Fi*' }
if ($NetworkName) {
    $profiles = $profiles | Where-Object { $_.Name -eq $NetworkName }
}
if (-not $profiles) {
    throw 'No Wi-Fi connection found. Connect to your home Wi-Fi first.'
}
foreach ($profile in $profiles) {
    if ($profile.NetworkCategory -ne 'Private') {
        Set-NetConnectionProfile -InterfaceIndex $profile.InterfaceIndex -NetworkCategory Private
    }
    Write-Host "Wi-Fi '$($profile.Name)' is set to Private."
}

$ruleName = 'JomEco phone access'
Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName $ruleName `
    -Description 'Lets phones on the local Wi-Fi reach the JomEco API (8080) and web app (8686).' `
    -Direction Inbound -Action Allow -Protocol TCP -LocalPort 8080, 8686 `
    -Profile Private -RemoteAddress LocalSubnet | Out-Null
Write-Host "Firewall rule '$ruleName' allows ports 8080 and 8686 from this Wi-Fi only."
