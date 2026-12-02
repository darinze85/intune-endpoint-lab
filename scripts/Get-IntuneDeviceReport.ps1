# Get-IntuneDeviceReport.ps1
# Read-only report of Intune managed devices, with a stale-device filter.
# Requires: Microsoft.Graph.DeviceManagement module (Microsoft Graph PowerShell SDK)

param(
    [string]$TenantId = "blanny.us",
    [int]$StaleDays = 14,
    [string]$OutPath = "$HOME/intune-device-report.csv"
)

# Request read-only scopes only (least privilege)
Connect-MgGraph -TenantId $TenantId -NoWelcome -Scopes `
    "DeviceManagementManagedDevices.Read.All",
    "DeviceManagementConfiguration.Read.All"

# -All follows paging so every device is returned, not just the first page
$devices = Get-MgDeviceManagementManagedDevice -All

$report = $devices | Select-Object DeviceName, OperatingSystem, OSVersion,
    ComplianceState, LastSyncDateTime

$report | Format-Table -AutoSize
$report | Export-Csv -Path $OutPath

# Devices that haven't checked in within $StaleDays days
$cutoff = (Get-Date).AddDays(-$StaleDays)
$stale = $devices | Where-Object { $_.LastSyncDateTime -lt $cutoff }
Write-Output "Stale devices (no sync in $StaleDays days): $($stale.Count)"
$stale | Select-Object DeviceName, LastSyncDateTime | Format-Table -AutoSize

Disconnect-MgGraph | Out-Null
