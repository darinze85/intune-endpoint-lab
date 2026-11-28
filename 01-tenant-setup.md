# 01: Tenant Setup

Preparing a Microsoft 365 tenant for Intune: custom domain, licensing, admin roles, MDM scope, authentication settings, and a Graph PowerShell workstation.

## Concepts

**Licensing: what actually includes Intune**

| License | Intune P1 | Entra ID | Defender |
|---|---|---|---|
| Microsoft 365 E5 | ✅ | P1 + P2 | Defender for Endpoint P2 |
| Microsoft 365 Business Premium | ✅ | P1 | Defender for Business |
| Office 365 E5 | ❌ | Free only | ❌ |

Office 365 E5 and Microsoft 365 E5 are easy to confuse, but only Microsoft 365 E5 includes Intune, Entra ID P1/P2 and Defender for Endpoint.

**Admin vs user accounts:** daily work is done as a licensed standard user. Admin work is done from a separate cloud-only admin account. In production, least-privilege roles like **Intune Administrator** or **Cloud Device Administrator** replace Global Admin.

**MDM user scope:** this controls which users' devices auto-enroll into Intune when they join Entra. If it's set to **None**, devices join Entra but stay unmanaged.

## Configuration

### 1. Custom domain (DNS hosted in Cloudflare)

1. In the **Microsoft 365 admin center**, go to **Settings > Domains > Add domain** and enter `blanny.us`.
2. Microsoft gives you a **TXT record** (`MS=ms########`) to prove you own the domain.
3. In **Cloudflare**, go to **DNS > Records** and add that TXT record at the root (`@`).
4. Back in Microsoft 365, click **Verify**. Cloudflare usually propagates within minutes.
5. Set `blanny.us` as the default domain, so new users get `@blanny.us` addresses.

**Optional: Intune enrollment records.** Without these, Windows can't auto-discover the enrollment server when a user types their email (see topic 2). In Cloudflare, add both with the proxy **off** (the gray cloud, "DNS only"):

| Type | Name | Target |
|---|---|---|
| CNAME | `enterpriseenrollment` | `enterpriseenrollment-s.manage.microsoft.com` |
| CNAME | `enterpriseregistration` | `enterpriseregistration.windows.net` |

### 2. Accounts

Created a test user (`daniel@blanny.us`) with a separate cloud-only admin account.

### 3. Licenses

Assigned Microsoft 365 E5 and Business Premium to the test user.

### 4. MDM scope

In **Entra admin center > Settings > Mobility > Microsoft Intune**, set **MDM user scope** to **All**. Left MAM scope separate.

### 5. MFA default method

Reviewed **system-preferred MFA**, which picks the strongest registered method for the user. A passkey outranks Microsoft Authenticator push, which is why sign-ins defaulted to the phone passkey and QR code.

## Admin workstation: Graph PowerShell on macOS

```bash
brew install --cask powershell@preview
pwsh-preview
```

```powershell
Install-Module Microsoft.Graph -Scope CurrentUser
Connect-MgGraph -TenantId "blanny.us" -Scopes "Device.Read.All","DeviceManagementManagedDevices.Read.All"
Get-MgContext | Select-Object Account, TenantId
```

**Check devices in Entra and Intune:**

```powershell
Get-MgDevice -All | Select-Object DisplayName, OperatingSystem, TrustType, IsManaged, IsCompliant, ApproximateLastSignInDateTime
Get-MgDeviceManagementManagedDevice -All | Select-Object DeviceName, OperatingSystem, ManagedDeviceOwnerType, ComplianceState, LastSyncDateTime, UserPrincipalName
Disconnect-MgGraph
```

| Field | What it tells you |
|---|---|
| `TrustType` | `AzureAd` = Entra joined · `Workplace` = Entra registered · `ServerAd` = hybrid joined |
| `IsManaged` | `True` = enrolled in Intune (MDM) |
| `ManagedDeviceOwnerType` | `company` = corporate-owned |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| License assignment failed with a conflict error | The Microsoft 365 Apps for business and Apps for enterprise service plans can't both be on one user | Turned off one of the conflicting service plans on the user |
| Device joined Entra but `IsManaged` was blank | MDM user scope was set to **None** | Set it to **All**, then disconnected and rejoined the device |
| Domain didn't verify | The TXT record was missing or still propagating | Checked the record in Cloudflare matched exactly, waited a few minutes, then verified again |

## Takeaways

- Confirm the license *SKU*, not just the name. "E5" alone doesn't tell you whether Intune is included.
- The MDM user scope is the most common reason a device joins Entra but never shows up in Intune.
- Intune's enrollment CNAMEs must be DNS only in Cloudflare. A proxied record breaks auto-discovery.
- Keeping a separate admin account matches how production tenants handle privileged access.
