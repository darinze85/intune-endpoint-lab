# 11: Scripts and remediations

Running PowerShell on managed devices through Intune: a one-time platform script, and a scheduled remediation that finds and fixes a security problem (the Print Spooler running on a device that doesn't need it), with before and after reporting.

## Concepts

Intune runs PowerShell through the **Intune Management Extension (IME)**, the same agent that installs Win32 apps ([topic 8](08-app-deployment.md)).

| | Platform scripts | Remediations |
|---|---|---|
| What it is | One PowerShell script | A pair: **detection** + **remediation** |
| When it runs | **Once** per device. It runs again only if the script changes | **On a schedule** (hourly, daily) and **on demand** |
| Use for | One-time setup | Problems that keep coming back: detect, fix, report |
| License | Any Intune license | Windows Enterprise E3/E5 (or equivalent) |

**How a remediation decides what to do**
- Detection script ends with **`exit 1`**: problem found, so Intune runs the remediation script.
- Detection script ends with **`exit 0`**: the device is fine, so nothing more happens.
- After remediating, detection runs again to confirm the fix.
- `Write-Output` text appears in the Intune report as the pre- and post-remediation detection output.

**Run context:** **SYSTEM** (full device rights, the default) or the signed-in user (for per-user settings).

**Report metrics**
- **Detection:** Without issues / With issues / Failed / Not applicable.
- **Remediation:** Issue fixed / **Recurred** / Failed. **Recurred** climbs when something keeps undoing the fix (a user, an app or a conflicting policy).

## Configuration

Scripts are in [`scripts/`](scripts/).

### 1. License confirmation (needed for remediations)

**Tenant administration > Connectors and tokens > Windows data** > **Windows license verification: On** (confirms the tenant owns Windows Enterprise E3/E5, included in Microsoft 365 E5).

### 2. Platform script: `PS-Set-LabMarker`

[`Set-LabMarker.ps1`](scripts/Set-LabMarker.ps1) writes a log line to `C:\ProgramData\IntuneLab\platform-script.log`.

| Setting | Value |
|---|---|
| Run using logged-on credentials | No (SYSTEM) |
| Enforce signature check | No |
| Run in 64-bit PowerShell host | Yes |
| Assigned to | `DG-Windows-Corporate` |

### 3. Remediation: `RM-Disable-PrintSpooler`

The Print Spooler service was behind the **PrintNightmare** vulnerabilities. Devices that never print are safer with it stopped and disabled.

- **Detection:** [`Detect-PrintSpooler.ps1`](scripts/Detect-PrintSpooler.ps1). Exits 1 if the Spooler is running or not set to Disabled.
- **Remediation:** [`Remediate-PrintSpooler.ps1`](scripts/Remediate-PrintSpooler.ps1). Stops the service and sets its startup type to Disabled.

| Setting | Value |
|---|---|
| Run using logged-on credentials | No (SYSTEM) |
| Enforce signature check | No |
| Run in 64-bit PowerShell | Yes |
| Assigned to | **`DG-Autopilot-Lab` only** (the VM) |
| Schedule | Hourly |

Disabling the Spooler means the device **can't print**, so it's scoped to the test VM, not the personal laptop. In production it would target devices that never print, such as kiosks or servers.

## Verification

**Platform script**
- On `AQABA`, after a sync:
  ```powershell
  Get-Content C:\ProgramData\IntuneLab\platform-script.log
  ```
  `Platform script ran on AQABA at 2026-11-30T13:40:00`

**Remediation, on `LAB-19995`**
- **Before:** `Get-Service Spooler` showed Running / **Automatic**.
- Triggered on demand with **Devices > LAB-19995 > Run remediation** (in the top action bar, next to **Sync**).
- **After:** startup type **Disabled**, service stopped.
- **Intune report:** Detection status **With issues: 1** (what detection found before the fix), Remediation status **Issue fixed: 1**, **Recurred: 0**.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `platform-script.log` didn't exist right after creating the script | The device hadn't picked up the new assignment yet | Synced the device (**Settings > Accounts > Access work or school > Info > Sync**). The script ran a few minutes later. `Restart-Service IntuneManagementExtension` also speeds this up |
| The device's **Remediations** page said "No remediation status found" | That page only shows results after the first run. It isn't where you trigger one | Used **Run remediation** from the device's top action bar |

Script failures are logged in `C:\ProgramData\Microsoft\IntuneManagementExtension\Logs\AgentExecutor.log`.

## Takeaways

- Platform scripts are one-time setup. Remediations keep enforcing on a schedule.
- The detection script's **exit code** drives everything: 1 = fix it, 0 = leave it alone.
- Use `Write-Output` so the reports show why a device was flagged.
- **Run remediation** on a device is the fastest way to test without waiting for the schedule.
- Scope disruptive fixes (like disabling printing) to the devices they're meant for.
