# 15: Graph automation

Using the Microsoft Graph PowerShell SDK from a Mac to report on Intune devices and trigger an action, and what I learned about how Graph permissions actually behave: scopes, consent, and why a 403 is useful.

## Concepts

| Idea | What it means |
|---|---|
| **Graph PowerShell SDK** | `Connect-MgGraph` plus cmdlets such as `Get-MgDeviceManagementManagedDevice`. `Invoke-MgGraphRequest` calls any endpoint directly when no cmdlet exists |
| **v1.0 vs beta** | v1.0 is stable. Beta has newer features but can change without notice |
| **Delegated vs application permissions** | **Delegated:** the script acts *as a signed-in user*, and the effective access is the overlap of the scopes and that user's role. **Application:** the script acts *as itself* (an app registration), with no user, and is the right model for unattended automation |
| **Scopes and least privilege** | Request only what the script needs. `.Read.All` for reports, and a write-level scope only for the script that writes |
| **Paging** | Graph returns results in pages. `-All` follows the pages so a report isn't silently incomplete |
| **Admin consent** | Tenant-wide approval of a permission for the Graph app. A user can also consent for themselves where the tenant allows it |

## Configuration

Run from the Mac in PowerShell 7 (`pwsh`), signed in with the lab admin account. Scripts are in [`scripts/`](scripts/).

### 1. Connect with read-only scopes

```powershell
Connect-MgGraph -TenantId "blanny.us" -Scopes "DeviceManagementManagedDevices.Read.All","DeviceManagementConfiguration.Read.All" -NoWelcome
(Get-MgContext).Scopes
```

### 2. Device report

```powershell
$devices = Get-MgDeviceManagementManagedDevice -All
$devices | Select-Object DeviceName, OperatingSystem, OSVersion, ComplianceState, LastSyncDateTime | Format-Table -AutoSize
$devices | Select-Object DeviceName, OperatingSystem, OSVersion, ComplianceState, LastSyncDateTime | Export-Csv -Path ~/intune-device-report.csv
```

The full script is [`Get-IntuneDeviceReport.ps1`](scripts/Get-IntuneDeviceReport.ps1).

### 3. Stale-device filter

```powershell
$cutoff = (Get-Date).AddDays(-14)
$stale = $devices | Where-Object { $_.LastSyncDateTime -lt $cutoff }
```

Devices with no check-in in 14 days are the ones to review for retirement or follow-up.

### 4. Write action: sync a device

```powershell
Connect-MgGraph -TenantId "blanny.us" -Scopes "DeviceManagementManagedDevices.Read.All","DeviceManagementManagedDevices.PrivilegedOperations.All" -NoWelcome
$vm = Get-MgDeviceManagementManagedDevice -Filter "deviceName eq 'LAB-19995'"
Sync-MgDeviceManagementManagedDevice -ManagedDeviceId $vm.Id
```

The sync ran without error on the lab VM. The script is [`Invoke-DeviceSync.ps1`](scripts/Invoke-DeviceSync.ps1).

## Verification

- `(Get-MgContext).Scopes` shows what the current session holds. This is the check to run before trusting a script's permissions.
- The device report listed the lab's enrolled devices, with the CSV export written to the home folder.
- The sync cmdlet returned without an error. I did not check the Intune audit log for the sync entry.

## What I learned about scopes and consent

**1. A 403 names the missing scope.** The first sync attempt failed with *Forbidden*, and the error text listed the exact permission needed: `DeviceManagementManagedDevices.PrivilegedOperations.All`. Reading the error was faster than guessing.

**2. `-Scopes` only adds.** I expected reconnecting with fewer scopes to shrink the session. It didn't. The session still showed write scopes, because the tenant already had **admin-consented grants** for the Graph PowerShell app from earlier connects, and a delegated session inherits those. The Enterprise application > Permissions > **Admin consent** tab listed **12 permissions**, 6 of them ReadWrite.

**3. Cleaning up grants.** I revoked the 6 ReadWrite admin-consent grants, leaving **6 read-only**. Write scopes then disappeared from read-only sessions.

**4. A personal consent persisted.** After reconnecting with only `.Read.All`, the session still listed `DeviceManagementManagedDevices.PrivilegedOperations.All`. I treated this as a one-time consent granted for my own account when the sync prompt appeared. It does not show on the Admin consent tab, and the User consent tab can't list personal grants (opening it triggered an org-wide consent prompt, which I cancelled). Removing it would need `DelegatedPermissionGrant.ReadWrite.All`, a more powerful scope than the one I was trying to remove. I left it in place. Its exposure is limited: it applies to my admin account only, it allows device actions only, and a script only uses it if the script asks for it. I did not confirm with a clean disconnect and reconnect that this is the cause, so this is my best explanation rather than a verified one.

**5. Which account to run it as.** With delegated permissions the session can only do what the signed-in user can do. The test user has no Intune role, so the scripts must run as the admin account. In a real tenant the person running them would hold the **Intune Administrator** role (or a read-only role such as Global Reader for the report scripts), not Global Administrator.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `Forbidden` / 403 on the sync | The session didn't have `DeviceManagementManagedDevices.PrivilegedOperations.All` | Reconnect with that scope. The error message names it |
| Reconnecting with fewer scopes still showed write scopes | Admin-consented grants on the Graph app are inherited by delegated sessions | Remove the grants in Enterprise applications > Microsoft Graph Command Line Tools > Permissions |
| Clicked **Consent on behalf of your organization** by accident | Option on the consent prompt | Check the Admin consent tab. The list still had the 6 read-only entries, so nothing org-wide was added |
| User consent tab opened a consent window | The portal asks for consent to read personal grants | Cancel it |
| Scope still listed after revoking | A personal grant, not a tenant grant | Left in place and documented (see above) |

## Takeaways

- **Check `(Get-MgContext).Scopes` before relying on a session.** It shows what you really have.
- A delegated session's power is the **scopes and the signed-in user's role**. Limit both.
- **Admin consent is tenant-wide and sticky.** Review the Admin consent tab periodically, and don't grant write scopes you don't need.
- Use `-All` so reports aren't cut off at the first page.
- **Unattended automation should use an app registration with application permissions and a certificate**, not a person's delegated session. I did not build that here; it's the next step and belongs with the Entra work in [entra-identity-lab](https://github.com/darinze85/entra-identity-lab).
