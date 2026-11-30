# 10: Update management

Controlling when and how Windows updates reach devices: a pilot ring that gets patches first, a broad ring that waits a week, a pinned Windows version, and approval rules for monthly, emergency and restart-free (hotpatch) security updates.

## Concepts

**Three kinds of updates**
- **Quality updates:** the monthly security and bug fixes. They're cumulative, so the latest one brings a device fully up to date.
- **Feature updates:** the yearly new Windows version (for example 26H2 to 27H2).
- **Driver updates:** hardware drivers and firmware.

**Intune doesn't host updates.** Devices still download from Windows Update. Intune sends the rules for when and how (Windows Update for Business).

**Release types in the monthly cycle**

| Type | What it is |
|---|---|
| **B week** | Patch Tuesday, the regular security update on the second Tuesday of each month |
| **D week** | Optional non-security previews of next month's fixes, released in the fourth week |
| **Out-of-band (OOB)** | Emergency releases outside the schedule, for example a zero-day fix |

**Policy types** (**Devices > By platform > Windows > Manage updates > Windows Updates**)

| Policy | What it controls |
|---|---|
| Update rings | Timing: deferrals, deadlines, grace periods, restart behavior, active hours |
| Feature updates | Which Windows version devices run. A device below the target is upgraded to it, and a device on it stays there |
| Quality updates | Approval per release type (automatic or manual), hotpatch, quick machine recovery |
| Driver updates | Driver approvals |

**Ring rollout:** a small pilot group gets updates first, and the broad group gets them after a deferral. If a patch breaks something, the broad ring can be **paused** before it spreads.

**Hotpatch:** qualifying B-week security updates install without a restart. It needs Windows Enterprise E3/E5, a recent Windows 11 version and virtualization-based security, and it's on by default for eligible devices since May 2026.

**Quick machine recovery (QMR):** if a device can't boot, Windows Recovery connects to the network and gets a remediation from Windows Update. It came out of the July 2024 CrowdStrike outage. QMR fixes devices that **won't start**, while out-of-band security updates patch devices that **are working**.

**Windows Autopatch:** Microsoft's managed version of this. The feature, quality and driver policies run on the Autopatch service in the background, and they don't support Entra **registered** (BYOD) devices. Both lab devices are Entra **joined**.

## Configuration

Both devices were already on **Windows 11 26H2**. `AQABA` is a personal laptop, so it's in the broad ring with gentle settings, and the VM (`LAB-19995`) is the pilot.

### 1. Reporting prerequisite

**Tenant administration > Connectors and tokens > Windows data** > **Enable features that require Windows diagnostic data in processor configuration: On**. Without it, per-device update reports stay empty.

### 2. Update rings

| Setting | `UR-Pilot` | `UR-Broad` |
|---|---|---|
| Quality update deferral | 0 days | **7 days** |
| Feature update deferral | 0 days | 0 days (the version is controlled by `FU-Win11-26H2`) |
| Upgrade Windows 10 devices to latest Windows 11 | No | No |
| Automatic update behavior | Auto install at maintenance time | Auto install at maintenance time |
| Active hours | 8 AM – 11 PM | 8 AM – 11 PM |
| Quality deadline / grace period | 1 day / 1 day | 3 days / 2 days |
| Assigned to | `DG-Autopilot-Lab` | `DG-Windows-Corporate`, **excluding** `DG-Autopilot-Lab` |

The exclusion keeps the VM (which is in both groups) from getting two conflicting rings.

### 3. Feature update policy: `FU-Win11-26H2`

Target version **Windows 11, version 26H2**, available as soon as possible, assigned to `DG-Windows-Corporate`. Both devices stay on 26H2 until the policy changes.

**Upgrade plan for the next version:** create `FU-Win11-27H2` for the pilot group, exclude the pilot from `FU-Win11-26H2` (a device should only be in one feature update policy), test it, then move the broad group over.

### 4. Quality update policy: `QU-Pilot`

| Release type | Approval | Available after |
|---|---|---|
| Monthly B week | Automatically approve | 0 days |
| Monthly D week preview | Manually review | n/a |
| Out-of-band security | **Automatically approve** | **0 days** |
| Out-of-band non-security | Manually review | n/a |
| Hotpatch for B-week updates | **Allow** | |
| Quick machine recovery updates | Automatically approve | |

Assigned to `DG-Autopilot-Lab` only. The pilot gets emergency security patches immediately, and that's this lab's zero-day path.

## Verification

- **Releases tab > 2026.11 B:** `UR-Pilot` first deployment **11/10/26** (Patch Tuesday) and `UR-Broad` **11/17/26** (seven days later). Both **Complete**. This shows the deferral working.
- **On the VM**, **Settings > Windows Update:** *"Your device will restart outside of active hours set by your organization"*. That confirms the ring's active hours reached the device.
- **Update history on the VM:** the 2026-11 security update and the 2026-11 critical update are listed.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| The quality update wizard had no **expedite** option | The newer quality update policy replaced it with per-release approvals. The Releases page notes that expedited releases are reported only for policies in a Windows Autopatch group | Used **out-of-band security: auto-approve, 0 days** on the pilot as the emergency path. Expedite through Autopatch groups is out of scope here |
| Every release on **Manage quality updates** showed *Needs review (0 of 1)*, even though B-week was set to auto-approve | Auto-approval applies to releases published after the policy exists. Older releases have to be approved by hand | Left as is. The next Patch Tuesday should approve itself for `QU-Pilot` |
| **Reported devices: Not available** on the release details | Per-device update reporting depends on the Windows diagnostic data setting, which was only just turned on | Wait. Data can take a day or more to show up |
| 2026.11 not in the VM's pending updates | It had already installed | Checked **Update history** instead of the pending list |

## Takeaways

- Rings plus a deferral turn every Patch Tuesday into a controlled pilot, and **pausing** a ring is the emergency brake for a bad patch.
- Feature update policies set the version devices run, so upgrades only happen when you move the target.
- Out-of-band security updates are for zero-days, and quick machine recovery is for devices that won't boot.
- Turn on Windows diagnostic data before relying on update reports.
- Keep the personal or production device in the cautious ring, and test on the pilot first.
