# 08: App Deployment

Deploying apps three ways: Microsoft Store apps, a Required Win32 app with custom MSI properties (Tailscale), and a self-service Available app in Company Portal (Firefox). Also covers handling apps that update themselves.

## Concepts

**App types in Intune**

| Type | Lab example | Notes |
|---|---|---|
| Microsoft Store app (new) | VLC, WhatsApp | Easiest. Installed through winget, and updates itself through the Store |
| Win32 app (`.intunewin`) | Tailscale, Firefox | Any `.exe` or `.msi`. Most flexible, and the most common in companies |
| Line-of-business (LOB) | A single `.msi` | Simpler, but less control than Win32 |
| Microsoft 365 Apps / Edge | Office, Edge | Built in, no packaging needed |

**What a Win32 app needs**
- **Package:** the installer wrapped into a `.intunewin` with Microsoft's **Win32 Content Prep Tool** (`IntuneWinAppUtil.exe`), which runs only on Windows.
- **Silent install and uninstall commands:** Intune installs in the background as SYSTEM, so the installer can't show any prompts.
- **Requirements:** for example architecture and minimum OS.
- **Detection rule:** how Intune knows the app is installed (MSI product code, file, or registry). A wrong detection rule is the most common cause of "Failed" apps that actually installed fine.

**Assignment intents**

| Intent | What happens | Who it targets |
|---|---|---|
| **Required** | Installs automatically | User **or** device groups |
| **Available** | Shows in Company Portal for the user to install | **User** groups only, because someone has to be signed in to choose it |
| **Uninstall** | Removes the app | User or device groups |

**Installer formats and architectures**
- **`.exe`:** a consumer installer, often one file for every architecture.
- **`.msi`:** a Windows Installer package with standard silent switches (`/qn`), a product code Intune can detect, and configurable properties. Built per architecture: **amd64/x64** (most PCs), **x86** (32-bit), **arm64** (ARM devices).

## Configuration

### 1. Microsoft Store apps: VLC and WhatsApp

Added as **Microsoft Store app (new)** and assigned as **Required** (see topic 2). The Intune Management Extension (IME) installed itself on the device for the first time to handle these.

### 2. Packaging (on `AQABA`)

```powershell
New-Item -ItemType Directory -Force -Path C:\IntuneApps\Tools, C:\IntuneApps\Tailscale\source, C:\IntuneApps\Tailscale\output, C:\IntuneApps\Firefox\source, C:\IntuneApps\Firefox\output

cd C:\IntuneApps\Tools
.\IntuneWinAppUtil.exe -c C:\IntuneApps\Tailscale\source -s tailscale-setup-1.104.7-amd64.msi -o C:\IntuneApps\Tailscale\output -q
.\IntuneWinAppUtil.exe -c C:\IntuneApps\Firefox\source -s "Firefox Setup 161.0.msi" -o C:\IntuneApps\Firefox\output -q
```

`-c` is the source folder, `-s` the installer, `-o` the output folder, and `-q` runs it without prompts. The MSIs came from the vendors' enterprise download pages (Tailscale's Packages page and Mozilla's Firefox for Enterprise page), not their regular download buttons.

### 3. Tailscale: Required, with install properties

| Setting | Value |
|---|---|
| Install command | `msiexec /i "tailscale-setup-1.104.7-amd64.msi" /qn TS_NOLAUNCH=yes TS_UNATTENDEDMODE=always TS_INSTALLUPDATES=always` |
| Uninstall command | `msiexec /x {product code}` (pre-filled) |
| Install behavior | System |
| Requirements | 64-bit · Windows 10 1607+ |
| Detection | File exists: `C:\Program Files\Tailscale\tailscale-ipn.exe` (see section 5) |
| Assignment | **Required** → `DG-Windows-Corporate` |

| Property | Purpose |
|---|---|
| `TS_NOLAUNCH` | Doesn't open the app during a silent install (not saved to the registry) |
| `TS_UNATTENDEDMODE=always` | Keeps Tailscale running with no user signed in |
| `TS_INSTALLUPDATES=always` | Lets Tailscale update itself |

Tailscale saves these properties under `HKLM\SOFTWARE\Policies\Tailscale`.

### 4. Firefox 161.0: Available in Company Portal

| Setting | Value |
|---|---|
| Install command | `msiexec /i "Firefox Setup 161.0.msi" /qn` (pre-filled from the MSI) |
| Detection | MSI product code (pre-filled). *Later replaced with a file rule, see [topic 14](14-monitoring-and-troubleshooting.md)* |
| Assignment | **Available for enrolled devices** → `UG-Dept-IT` |

The user opens **Company Portal** on the device and clicks **Install**.

### 5. Apps that update themselves

Tailscale, Firefox and the Store apps all update directly from their vendors, so no repackaging is needed for routine updates. The catch is **detection**: Tailscale's original MSI rule matched the product code of version 1.104.7. A self-update often installs an MSI with a new product code, so Intune would decide the Required app was missing and try to reinstall the old version.

**Fix:** switched Tailscale to a version-agnostic **File** rule (`tailscale-ipn.exe` exists). Firefox kept its MSI rule at first. Its updater patches files in place, and since it's an Available app, Intune never forces a reinstall. **Update:** in [topic 14](14-monitoring-and-troubleshooting.md) Firefox showed **Failed (0x87D1041C)** on both devices even though it was installed, because the MSI product code no longer matched. It was switched to a file-exists rule on `firefox.exe` as well.

Companies use one of two approaches:
1. Let apps update themselves and use version-agnostic detection (this lab).
2. Turn off self-updates and push each version through Intune with **supersedence**, for tighter control and testing.

## Verification

- **Intune:** both apps showed **Installed** under **Device install status**.
- **Firefox:** appeared in Company Portal on `AQABA` for `daniel@blanny.us` and installed from there.
- **Tailscale properties reached the device:**
  ```powershell
  Get-ItemProperty "HKLM:\SOFTWARE\Policies\Tailscale"
  ```
  ```
  InstallUpdates : always
  UnattendedMode : always
  ```
  Tailscale didn't open during the install, which shows `TS_NOLAUNCH` worked.
- **After the detection change:** the app still showed **Installed**, with no reinstall.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Tailscale failed: "This installation package could not be opened" (**1619**) | The install command referenced a file name that didn't match the MSI in the package (a version placeholder was left in) | Confirmed the real name with `dir`, corrected the command, synced, and restarted the IME |
| Firefox failed on its first Company Portal install (**1618**) | Another MSI install was running: the IME was busy retrying the broken Tailscale install, and Windows Installer allows only one at a time | Nothing needed. Intune's default return codes treat 1618 as **Retry**, and it installed once Tailscale was fixed |
| Packaging folders weren't created | The multi-line PowerShell command broke when pasted | Ran it as a single line |
| A command errored with "A positional parameter cannot be found" | A copied `-` turned into a typographic dash, so PowerShell didn't recognize the parameter | Retyped the dash, or used a simpler command |
| Intune said "hasn't synced in 2 hours", but apps installed instantly | The MDM sync (policies) and the IME (apps and scripts) run on separate cycles | Synced the device and restarted the IME service to process apps right away |

**Useful commands and logs**
```powershell
Restart-Service IntuneManagementExtension    # make the IME check for apps now (admin)
Select-String -Path "C:\ProgramData\Microsoft\IntuneManagementExtension\Logs\AppWorkload*.log" -Pattern "exit code" | Select-Object -Last 20
```
`AppWorkload.log` records every install attempt with its return code.

## Takeaways

- An `.msi` makes Win32 apps easier: standard silent switches, automatic detection, and configurable properties.
- Install commands must match the file name inside the package exactly.
- One broken app can hold up others. Return codes like **1618 = Retry** are why Intune recovers by itself.
- Plan for self-updating apps: use version-agnostic detection, or turn off self-updates and use supersedence.
- Required pushes an app; Available offers it. Available apps go to **user** groups.
