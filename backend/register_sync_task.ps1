# Schedules run_station_sync.ps1 daily in Windows Task Scheduler, for the
# local XAMPP setup. On a hosted server use cron instead (see DEPLOY.md).
#
#   .\backend\register_sync_task.ps1            # daily at 03:30
#   .\backend\register_sync_task.ps1 -At 05:00
#   Unregister-ScheduledTask -TaskName 'JomCharge station sync'   # to remove
#
# The task runs as the current user, so it can read the user environment
# variables that hold the database and Open Charge Map credentials.
param([string]$At = '03:30')

$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot 'run_station_sync.ps1'
$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`""
$trigger = New-ScheduledTaskTrigger -Daily -At $At
# Run when the laptop wakes if 03:30 was missed; never run twice at once.
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable `
    -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 30)

Register-ScheduledTask -TaskName 'JomCharge station sync' -Action $action `
    -Trigger $trigger -Settings $settings `
    -Description 'Refreshes Johor charging stations from Open Charge Map.' -Force |
    Out-Null
"Scheduled 'JomCharge station sync' daily at $At. Log: $env:LOCALAPPDATA\JomCharge\station-sync.log"
