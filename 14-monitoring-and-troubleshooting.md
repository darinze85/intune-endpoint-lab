# 14: Monitoring and troubleshooting

Using Intune's reports, per-user views, audit logs and device-side tools to find out why something isn't working. Two real cases from the lab: a noncompliant device, and a Win32 app that installed but reported Failed.

## Concepts

Troubleshooting works in three layers: **tenant-wide reports**, **per-user or per-device views**, and **logs on the device**.

| Layer | Where | Use it for |
|---|---|---|
| Reports | **Devices > Monitor** | Fleet health: noncompliant devices, policies with errors, encryption status, device actions |
| Per-user / per-device | **Troubleshooting + support > Troubleshoot**, device page > Device compliance / App install status | "Why didn't *this* user or device get *that* policy or app?" |
| Intune audit log | **Tenant administration > Audit logs** | Who changed what in Intune, and when |
| Entra audit and sign-in logs | **Entra > Monitoring** | Role changes, Conditional Access edits, and why a sign-in passed or was blocked |
| On the device | `manage-bde`, `dsregcmd /status`, IME logs, Event Viewer | What actually happened |

**Which audit log:** Intune's audit log records changes made in Intune (policies, apps, wipes, approvals). Role assignments (for example removing Global Administrator) and Conditional Access changes are in the **Entra** audit log.

**Method:** work out who or what is affected, check assignment and group membership, read the status (Succeeded, Pending, Error, Conflict, Not applicable), read the error code, then go to the device logs.

## Case 1: noncompliant device

**Symptom:** the Noncompliant devices report listed the Autopilot VM, which also showed as *Intune compliant: false* on EPM requests.

**Trace**
1. **Devices > Monitor > Noncompliant devices** showed the VM and the policy `CP-Windows-Baseline`.
2. The device's per-setting view showed **Encryption of data storage on device** as not compliant.
3. On the VM, `manage-bde -status C:` showed **100% encrypted but Protection Off**, with only a **Numerical Password** protector and no TPM protector.
4. `manage-bde -protectors -enable C:` failed with *Group Policy settings require the use of TPM-only at startup*.
5. `Get-Tpm` showed the TPM was present and ready. `manage-bde -protectors -add C: -TPM` then failed because BitLocker **detected a bootable CD or DVD** (a Windows ISO still mounted in the Hyper-V virtual DVD drive).

**Fix:** ejected the ISO, ran `manage-bde -protectors -add C: -TPM`, then `manage-bde -protectors -enable C:`. Status changed to **Protection On** with TPM and Numerical Password protectors. After a sync, all three settings in `CP-Windows-Baseline` showed **Compliant**, and the recovery key was present in Entra.

## Case 2: app shows Failed but is installed

**Symptom:** Troubleshoot > test user showed **10 installed, 2 failed**. The Device install status list showed **Mozilla Firefox** as Failed on both devices, with every other app installed on both.

**Trace**
1. The same app failing on every device pointed at the **app definition**, not the devices.
2. Error code **0x87D1041C**: the app was not detected after the install.
3. `Get-Package *Firefox*` showed Firefox installed on both devices.
4. The detection rule was a single **MSI product code**. The installed build didn't match that code, so Intune could not find the app and reported the install as failed.

**Fix:** replaced the MSI rule with a **File** rule: path `C:\Program Files\Mozilla Firefox`, file `firefox.exe`, **File or folder exists**. After a sync, both devices showed **Installed**, with no reinstall. The audit log recorded the change as **Patch MobileApp**.

## First three places to check when a deployed app isn't installing

1. **Device install status** (Apps > the app > Device install status): which devices failed, and what the state and **error code** are. If every device fails the same way, suspect the app definition.
2. **The app's detection rules** (Properties > Detection rules): does the rule match what the installer actually creates? A wrong rule reports a successful install as Failed.
3. **The error code and the device's IME log**: `C:\ProgramData\Microsoft\IntuneManagementExtension\Logs`. The error code often says where to look before you open a log (`0x87D1041C` pointed straight at the detection rule).

## Reading the audit log

The export covered Nov 30 to Dec 2 and matched the work done in the lab: update ring and feature update policy creation (including a rename, visible as a Patch on the same object ID), script and remediation creation and assignment, the on-demand remediation, EPM policy creation with assignments, the app protection policy, the selective wipe, an elevation request approval, and the Firefox detection rule change. Each entry shows the actor, the application, the target object, the time and the result.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Couldn't find Audit logs under Devices > Monitor | It's under **Tenant administration** in current Intune | Open Tenant administration > Audit logs |
| Pasted commands in the VM failed or showed the `>>` prompt | The prompt was pasted with the command, or a quote or parenthesis was left unclosed | Press **Ctrl + C**, then type one command at a time |
| App marked Failed with error 0x87D1041C | The detection rule doesn't match what the installer created | Check that the app is installed, then fix the rule. A file-exists rule is more robust than an MSI code |
| Policy status tile showed all zeros | Not confirmed in this lab. The policy was assigned (the audit log shows the assignment one second after creation) | Recorded as unresolved. Check assignments first, then device sync |

## Takeaways

- Start with the report, then the user or device view, then the error code, then device logs.
- **The same failure on every device points at the policy or app, not the device.**
- An error code can tell you where to look before you open a log.
- A "healthy" status can hide the real state: 100% encrypted still had Protection Off.
- Know which audit log to check: Intune for policy and app changes, Entra for roles and Conditional Access.
