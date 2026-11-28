# 04: Compliance Policies

Defining what a "healthy" device means, enforcing it with noncompliance actions, and closing the gap where devices without a policy count as compliant.

## Concepts

**What compliance does:** a compliance policy checks a device against requirements (OS version, encryption, password) and marks it **Compliant** or **Not compliant**. On its own it doesn't block anything. Conditional Access (topic 7) uses that state to allow or deny access to company resources.

**Tenant-wide compliance settings** (**Endpoint security > Device compliance > Compliance settings**)

| Setting | Default | Why it matters |
|---|---|---|
| Mark devices with no compliance policy assigned as | **Compliant** | With the default, a device nobody assigned a policy to still counts as compliant and passes Conditional Access |
| Compliance status validity period | 30 days | A device that stops checking in becomes noncompliant after this many days |

**Actions for noncompliance:** each policy can have a timeline of escalating actions, such as marking the device noncompliant, emailing the user, sending a push notification, or retiring the device. A grace period gives users time to fix the problem before access is blocked.

**Encryption checks: two different settings**

| Setting | Checks | Note |
|---|---|---|
| Device Health: **Require BitLocker** | BitLocker state reported by Device Health Attestation at boot | Only updates after a restart |
| System Security: **Require encryption of data storage on device** | Whether the drive is encrypted | Reported by the device at check-in |

## Configuration

### 1. Close the "no policy = compliant" gap

Set **Mark devices with no compliance policy assigned as** to **Not compliant**, so every device has to be covered by a policy to pass.

### 2. Windows compliance policy

**Intune > Devices > Compliance > Create policy > Windows 10 and later**

- **Name:** `CP-Windows-Baseline`
- **Settings:**

| Category | Setting | Value |
|---|---|---|
| Device Properties | Minimum OS version | Set to a supported build |
| System Security | Require encryption of data storage on device | Require |
| System Security | Require a password to unlock mobile devices | Require |

- **Assigned to:** `DG-Windows-Corporate`

`AQABA` passed the encryption check without any BitLocker policy being deployed, because Windows 11 turns on automatic device encryption on supported hardware. That's worth checking on any device you expect to fail.

### 3. Actions for noncompliance

| Action | Schedule |
|---|---|
| Mark device noncompliant | Immediately |
| Send email to end user | Uses a notification message template (**Compliance > Notifications**) |

## Verification: testing a noncompliant state

1. `AQABA` is on build **10.0.26300**. Set **Minimum OS version** *above* that build to force a failure.
2. Synced from Intune, then from the device (**Access work or school > Info > Sync**).
3. `AQABA` changed to **Not compliant**, with the OS version setting named as the reason.
4. Set the minimum OS back to a build at or below 10.0.26300, then synced again. `AQABA` returned to **Compliant**.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Policy had no effect on the device | The policy wasn't assigned to any group | Assigned it to `DG-Windows-Corporate` |
| Device still showed the old state after a change | The device hadn't checked in yet | Synced from Intune, then from the device; allowed a few minutes for the report |
| Device and policy views didn't match | Each view in the portal refreshes on its own schedule | Waited, then checked the device's **Device compliance** tab as the most accurate view |

## Takeaways

- Always change the default **no policy = Compliant** setting. Otherwise, any unassigned device passes Conditional Access.
- Testing a policy by forcing a failure (like a minimum OS above the current build) proves it works without changing the device.
- Check what a device already does by default. Automatic device encryption meant the encryption requirement passed with no extra configuration.
- Compliance is the signal and Conditional Access does the enforcing. Email notifications tell users what to fix before they lose access.
