# 02: Enrollment

Joining a Windows 11 device to Microsoft Entra ID, auto-enrolling it into Intune, and confirming management with the first app deployments.

## Concepts

**Device identity types**

| Type | `TrustType` | What it means | Typical use |
|---|---|---|---|
| Entra registered | `Workplace` | A work account is added to a personal device; the device stays personal | BYOD |
| Entra joined | `AzureAd` | The device's identity belongs to the organization; users sign in with work accounts | Cloud-first corporate devices |
| Hybrid joined | `ServerAd` | Joined to on-prem Active Directory and registered in Entra | Organizations with on-prem AD |

**Auto-enrollment:** when a user in the MDM user scope (topic 1) joins a device to Entra, Windows automatically enrolls it into Intune. Entra-joined devices show as **Corporate** ownership.

**How often devices check in**

| What | How often |
|---|---|
| Windows MDM check-in after enrollment | About every 3 minutes at first, then every 15 minutes, then about every 8 hours |
| Intune Management Extension (Win32/Store apps, scripts) | About every 60 minutes |
| Changes made by an admin | Intune sends a push notification to prompt an earlier check-in |

## Configuration

1. On the Windows 11 device (`AQABA`), go to **Settings > Accounts > Access work or school > Connect**.
2. Click the **Join this device to Microsoft Entra ID** link at the bottom. Don't just type the email in the main field, because that *registers* the device instead of joining it.
3. Sign in as `daniel@blanny.us` and confirm the organization.
4. Restart, then sign in to Windows with the work account.

### First app deployments (Microsoft Store apps)

1. In **Intune > Apps > Windows > Add**, choose **Microsoft Store app (new)**.
2. Search for and add **VLC** and **WhatsApp**.
3. Assign them as **Required** to the test user.
4. The **Intune Management Extension** installs itself on the device the first time a Store or Win32 app is assigned, then installs the apps.

## Verification

**On the device (Command Prompt):**

```cmd
dsregcmd /status
```

| Field | Expected |
|---|---|
| `AzureAdJoined` | `YES` |
| `DomainJoined` | `NO` (cloud-only, not hybrid) |
| `MdmUrl` | Populated with the Intune enrollment URL |

**From the Mac (Graph PowerShell):**

```powershell
Get-MgDevice -All | Select-Object DisplayName, TrustType, IsManaged
Get-MgDeviceManagementManagedDevice -All | Select-Object DeviceName, ManagedDeviceOwnerType, ComplianceState, UserPrincipalName
```

Expected: `TrustType = AzureAd`, `IsManaged = True`, owner type `company`.

**In Intune:** `AQABA` appears under **Devices > Windows**, and the device has a **Sync** button under **Access work or school > Info**.

**Apps:** Windows showed "Microsoft Intune software distribution: VLC installed successfully", and both apps showed as Installed in Intune.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| "Couldn't auto-discover a management endpoint" | No `enterpriseenrollment` DNS record for the custom domain (topic 1) | Used the **Join this device to Microsoft Entra ID** link instead |
| `TrustType` showed `Workplace` | The device was *registered*, not joined | Disconnected the work account and rejoined using the join link |
| Joined, but missing from Intune (`IsManaged` blank) | MDM user scope was **None** | Set it to **All** (topic 1) and rejoined |
| Rejoining only offered an email field; join link missing | Leftover account state from the previous connection | Fully disconnected, signed in as the local admin, then joined again |
| Apps stuck on "Waiting for install status"; no IME folder | The Intune Management Extension hadn't installed yet | Waited for the next check-in. IME installed, then the apps followed |
| App installed on the device but Intune still showed "Not installed" | Reporting delay between the device and the portal | Waited. The status updated on a later check-in |

**Useful logs on the device**

- **Event Viewer:** Applications and Services Logs > Microsoft > Windows > **DeviceManagement-Enterprise-Diagnostics-Provider > Admin** (enrollment and policy events)
- **IME logs:** `C:\ProgramData\Microsoft\IntuneManagementExtension\Logs\` (`AppWorkload.log` for app installs)

## Takeaways

- **Register vs join matters.** A device that's registered instead of joined won't auto-enroll as corporate. `dsregcmd /status` tells you which one you have in seconds.
- Status in Intune lags behind the device. Check the device itself before assuming something failed.
- The IME only appears once there's something for it to do, such as a Store or Win32 app or a script.
