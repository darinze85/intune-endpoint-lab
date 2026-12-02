# Invoke-DeviceSync.ps1
# Write action: asks one managed device to check in with Intune now.
# Needs DeviceManagementManagedDevices.PrivilegedOperations.All, which is a
# write-level scope. Only run it when you mean to; use the read-only report script otherwise.

param(
    [Parameter(Mandatory)][string]$DeviceName,
    [string]$TenantId = "blanny.us"
)

Connect-MgGraph -TenantId $TenantId -NoWelcome -Scopes `
    "DeviceManagementManagedDevices.Read.All",
    "DeviceManagementManagedDevices.PrivilegedOperations.All"

$device = Get-MgDeviceManagementManagedDevice -Filter "deviceName eq '$DeviceName'"
if (-not $device) { Write-Error "Device '$DeviceName' not found."; return }

Sync-MgDeviceManagementManagedDevice -ManagedDeviceId $device.Id
Write-Output "Sync requested for $DeviceName."

Disconnect-MgGraph | Out-Null
