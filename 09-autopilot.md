# 09: Windows Autopilot

Provisioning a brand-new Windows device with zero IT touch: registering its hardware hash, targeting a deployment profile, holding the user on an Enrollment Status Page, and finishing with silent BitLocker encryption. Built on a Hyper-V VM so the personal laptop never had to be wiped.

## Concepts

**What Autopilot does:** it turns a new or reset device into a managed corporate device during the **out-of-box experience (OOBE)**. The user connects to Wi-Fi and signs in with their work account; the device joins Entra, enrolls in Intune, and installs its apps and policies on its own. It's how companies ship laptops straight to remote employees.

**Registration vs enrollment**
- **Registration:** the device's **hardware hash** is uploaded to the Autopilot service, which tells Microsoft that a device with this fingerprint belongs to the tenant, so it gets the tenant's setup at OOBE. Nothing is managed yet.
- **Enrollment:** happens during OOBE, when the user signs in. That's when the device joins Entra and Intune starts managing it.

**Who registers devices in the real world:** normally the OEM or reseller (Dell, Lenovo, HP, CDW) uploads hashes at purchase, so IT never touches the laptop. IT registers manually with `Get-WindowsAutopilotInfo` (online, or `-OutputFile` to a CSV for bulk import) for:
- existing hardware bought before Autopilot
- out-of-channel purchases, such as retail
- motherboard replacements, which change the hash
- testing profiles, as in this lab

Related options: **"Convert all targeted devices to Autopilot"** auto-registers devices that Intune already manages, and **Autopilot device preparation** (the newer version) skips hash registration entirely.

**Building blocks**

| Piece | What it does |
|---|---|
| Hardware hash | The device's fingerprint, used for registration |
| Group tag | A label on the registration, used to target profiles with a dynamic group |
| Deployment profile | Controls OOBE: join type, user-driven vs self-deploying, hidden screens, user account type, naming template |
| Enrollment Status Page (ESP) | Holds the user on a progress screen until required apps and policies are installed |

**BitLocker and the TPM:** the **Trusted Platform Module** is a hardware (or virtual) security chip that stores BitLocker's key and only releases it if the boot process hasn't been tampered with. That allows silent, PIN-free encryption, with the 48-digit recovery key escrowed in Entra as the fallback. **"Encrypted" isn't the same as "protected"**: automatic device encryption can leave a drive encrypted with its key unprotected ("waiting for activation") until a BitLocker policy adds protectors.

## Configuration

### 1. Test VM (on `AQABA`)

`AQABA` runs Windows Enterprise (upgraded from Pro by the M365 E5 license, called subscription activation), so Hyper-V is available.

```powershell
Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All
New-Item -ItemType Directory -Force -Path C:\HyperV\ISO
New-VM -Name "AP-Test01" -Generation 2 -MemoryStartupBytes 8GB -NewVHDPath "C:\HyperV\AP-Test01.vhdx" -NewVHDSizeBytes 80GB -SwitchName "Default Switch"
Set-VMProcessor -VMName "AP-Test01" -Count 4
Set-VMKeyProtector -VMName "AP-Test01" -NewLocalKeyProtector
Enable-VMTPM -VMName "AP-Test01"
Add-VMDvdDrive -VMName "AP-Test01" -Path "C:\HyperV\ISO\Win11.iso"
Set-VMFirmware -VMName "AP-Test01" -FirstBootDevice (Get-VMDvdDrive -VMName "AP-Test01")
Set-VM -Name "AP-Test01" -AutomaticCheckpointsEnabled $false
```

Installed Windows 11 Pro (no product key) from Microsoft's x64 ISO, stopped at the first OOBE screen, and used **checkpoints** to rerun Autopilot in seconds.

### 2. Register the hardware hash (inside the VM, at OOBE)

At the region screen, **Shift + F10** opens a command prompt:

```powershell
powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
Install-Script -Name Get-WindowsAutopilotInfo -Force
$env:Path += ";C:\Program Files\WindowsPowerShell\Scripts"
Get-WindowsAutopilotInfo -Online -GroupTag "Lab-AP"
```

Signed in with the admin account (MFA required by `CA-Require-MFA-Admins`). The VM appeared under **Intune > Devices > Windows > Enrollment > Windows Autopilot devices** as *Microsoft Corporation / Virtual Machine*, with group tag `Lab-AP`.

### 3. Dynamic group: `DG-Autopilot-Lab`

```
(device.devicePhysicalIds -any (_ -eq "[OrderID]:Lab-AP"))
```

Autopilot stores the group tag as `[OrderID]`, so every device tagged `Lab-AP` joins this group.

### 4. Deployment profile: `AP-Profile-Lab`

| Setting | Value |
|---|---|
| Convert all targeted devices to Autopilot | **No**, so existing devices like `AQABA` are never pulled in |
| Deployment mode | User-Driven |
| Join type | Microsoft Entra joined |
| License terms / Privacy / Change account options | Hidden |
| User account type | Standard |
| Device name template | `LAB-%RAND:5%` (names are limited to 15 characters, and the VM's serial is too long for `%SERIAL%`) |
| Assignment | `DG-Autopilot-Lab` only |

Profile status went **Not assigned → Pending → Assigned**.

### 5. Enrollment Status Page: `ESP-Lab`

Shows app and profile progress, and **blocks device use until Tailscale is installed** (required for `DG-Windows-Corporate`, topic 8). Assigned to `DG-Autopilot-Lab`.

### 6. Company Portal

Added **Company Portal** (Microsoft Store app) as **Required** for `DG-Windows-Corporate`, so every corporate device gets it automatically.

### 7. BitLocker: `ES-BitLocker-Lab` (VM only)

**Endpoint security > Disk encryption > Windows > BitLocker**, assigned **only** to `DG-Autopilot-Lab`, so the personal laptop is never encrypted by policy.

| Setting | Value | Why |
|---|---|---|
| Require Device Encryption | Enabled | Turns BitLocker on |
| Allow Warning For Other Disk Encryption | Disabled | Silent encryption, with no prompt |
| Allow Standard User Encryption | Enabled | Silent encryption for non-admin users |
| Configure Recovery Password Rotation | Refresh on for Entra-joined devices | Rotates the key after it's used |
| OS drive encryption method | XTS-AES 256-bit | |
| Enforce drive encryption type | Used space only | Fast on a fresh disk |
| Require additional authentication at startup | Enabled: **Require TPM**; startup PIN, key, and key + PIN **Do not allow**; BitLocker without a TPM **False** | TPM-only unlock. Any "Allow" option can require user input, which breaks silent encryption |
| OS drive recovery | Omit recovery options from the wizard; save recovery info to Entra; **don't enable BitLocker until it's stored**; store recovery passwords and key packages | The recovery key is always escrowed |

## Verification

- **Autopilot applied:** a branded sign-in at OOBE, the ESP ran through *Device preparation → Device setup → Account setup*, and the device was named **`LAB-19995`**.
  ```powershell
  Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Provisioning\Diagnostics\Autopilot" | Select-Object CloudAssignedTenantDomain, DeploymentProfileName
  ```
  `CloudAssignedTenantDomain = blanny.us`. `DeploymentProfileName` was blank, which is normal on some builds.
- **Apps:** VLC, Tailscale and Company Portal installed. Firefox installed from Company Portal (topic 8).
- **Intune:** one **Corporate** record for `LAB-19995`.
- **BitLocker before the policy:** `FullyEncrypted`, ProtectionStatus **Off**, no key protectors, meaning automatic device encryption was "waiting for activation". The device was noncompliant, and Company Portal reported that it couldn't access company resources (topic 7's Conditional Access at work).
- **BitLocker after the policy:**
  ```powershell
  Get-BitLockerVolume -MountPoint C: | Select-Object VolumeStatus, ProtectionStatus, KeyProtector
  ```
  `FullyEncrypted` · ProtectionStatus **On** · `{Tpm, RecoveryPassword}`. The recovery key showed under **LAB-19995 > Tools > BitLocker recovery keys** after a key rotation (see troubleshooting).
- **Compliance:** *pending at the time of writing*. The encryption result had not yet updated after the fix. **Update:** by [topic 14](14-monitoring-and-troubleshooting.md) the VM was noncompliant again. `manage-bde` showed 100% encrypted with protection Off and only a recovery password protector, and the cause was found and fixed there. After that, `CP-Windows-Baseline` showed all settings Compliant and the recovery key was present in Entra.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `Add-VMDvdDrive`: "cannot find the path specified" (`0x80070003`) | The `C:\HyperV\ISO` folder didn't exist | Created it with `New-Item -ItemType Directory` |
| `Add-VMDvdDrive`: "cannot find the file specified" (`0x80070002`) | Renaming the ISO in File Explorer with extensions hidden produced `Win11.iso.iso` | Found it with `Get-ChildItem C:\HyperV -Recurse`, fixed it with `Rename-Item`, and turned on **View > Show > File name extensions** |
| Searching `C:\Users` for the ISO found nothing | It had already been moved; also, in an admin PowerShell opened as another account, `$HOME` points to that account's profile | Searched the destination folder instead |
| "Disk isn't initialized" when trying to start the VM | Double-clicking the `.vhdx` in File Explorer mounts it as a blank drive on the host | `Dismount-VHD`; started the VM from **Hyper-V Manager > Connect > Start** |
| VM failed to start: file "in use by another process" (`.avhdx`) | The base disk was still mounted on the host, and the `.avhdx` was an automatic checkpoint that depends on it | Dismounted all disks; turned off automatic checkpoints (`Set-VM -AutomaticCheckpointsEnabled $false`) |
| Boot Summary: "SCSI DVD: The boot loader failed" | The "Press any key to boot from CD or DVD" prompt timed out; the mouse doesn't work on Hyper-V firmware screens | **Action > Reset**, clicked into the VM, and pressed Enter right away. Backup: **Clipboard > Type clipboard text** |
| `Get-WindowsAutopilotInfo` "is not recognized" | `Install-Script` saves to a folder that isn't on the current session's PATH | `$env:Path += ";C:\Program Files\WindowsPowerShell\Scripts"`, or ran the `.ps1` by full path |
| First run: default name `DESKTOP-DUNM43A`, normal setup, blank Autopilot registry values | The checkpoint was taken after OOBE had network but **before** registration, so OOBE had cached "no profile" | Applied the checkpoint, restarted once at OOBE (`shutdown /r /t 0`), confirmed the registry showed the tenant before signing in, then took a new checkpoint |
| Duplicate Intune records for the VM (one Personal, one Corporate) | Enrollments from the first setup attempt | Deleted the stale records in Intune and their `DESKTOP-*` objects in Entra, **keeping** the Autopilot registration and its serial-number device object |
| Checkpoint of the running VM stuck at 86% | A running checkpoint saves all 8 GB of memory | Shut the VM down first; the checkpoint then finished instantly |
| Drive encrypted, but protection Off and the device noncompliant | Automatic device encryption had left the key unprotected | `ES-BitLocker-Lab` added the TPM and recovery password protectors and turned protection on |
| Protection On, but "No BitLocker recovery key found"; compliance error `2016281112` (`0x87D1FDE8`, Remediation failed) | Activation completed without escrowing the key | **LAB-19995 > Secure > BitLocker key rotation** (it's under *Secure* in the newer layout, not Remote actions). Fallback: `BackupToAAD-BitLockerKeyProtector` on the device |
| Daniel could elevate with a simple Yes/No prompt on the VM | The profile was set to Standard, but daniel held the **Global Administrator** role, which automatically makes a user a local admin on every Entra-joined device | Removed the role. After a restart he was a standard user (see [topic 12](12-endpoint-privilege-management.md)) |
| Repeated syncs didn't update compliance | Syncing too often gets throttled; compliance updates over one or two check-ins | Stopped syncing and waited |

## Takeaways

- Registration is not enrollment: the hash only tells the Autopilot service who owns the device.
- Take OOBE checkpoints **after** registration, with the VM **off**, and confirm the profile in the registry before signing in.
- The ESP is what guarantees a device is set up before anyone uses it.
- "Encrypted" isn't "protected". Check `ProtectionStatus` and the key protectors, and confirm the recovery key is actually escrowed.
- Silent BitLocker needs TPM-only startup. Any "Allow" PIN or key option can block it.
- Scope risky policies (like BitLocker) to a test group, so the rest of the fleet isn't affected.
