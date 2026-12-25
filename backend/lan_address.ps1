# Dot-source this file: provides Get-JomEcoLanAddress.

# The PC's IPv4 address on the network that reaches the internet (normally
# Wi-Fi), so a phone on the same network can open the app. Adapters without a
# gateway, such as VirtualBox host-only networks, are skipped.
function Get-JomEcoLanAddress {
    $config = Get-NetIPConfiguration |
        Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' -and $_.IPv4Address } |
        Sort-Object { $_.InterfaceAlias -notlike 'Wi-Fi*' } |
        Select-Object -First 1
    if (-not $config) {
        throw 'No Wi-Fi or network connection found. Connect the PC to the same Wi-Fi as your phone.'
    }
    return ($config.IPv4Address | Select-Object -First 1).IPAddress
}
