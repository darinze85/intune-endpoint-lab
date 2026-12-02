# 13: App protection (MAM)

Protecting company data on a personal iPhone without enrolling it: an app protection policy on Microsoft Edge, tested with a PIN, a copy/paste block and work/personal profile separation, plus a Conditional Access policy in report-only mode to see what enforcement would do.

## Concepts

| | MDM (topics 2–12) | MAM |
|---|---|---|
| What's managed | The whole device | Only work apps and the work data in them |
| Device enrolled? | Yes | No (**MAM without enrollment**, or MAM-WE) |
| Typical use | Company-owned devices | **BYOD**: personal phones |
| Wipe | Full device wipe | **Selective wipe**: work data only |

**App protection policies (APP)**
- They target **users, not devices**, and apply when a user signs in to a supported app (Outlook, Teams, Edge, OneDrive, Word...) with a work account.
- The policy follows the **work account inside the app**. Personal accounts and data in the same app are untouched, which is what makes MAM acceptable on a personal phone.

| Section | What it controls |
|---|---|
| Data protection | Copy/paste, Save as, sharing to other apps, backups, printing |
| Access requirements | App PIN or Face ID, recheck after inactivity |
| Conditional launch | Jailbroken devices, minimum OS, offline grace period, wipe after failed PINs |

**Enforcement:** an app protection policy only protects data inside protected apps. The Conditional Access grant **Require app protection policy** makes sure M365 can only be reached from those apps. On iOS it relies on **Microsoft Authenticator** as the broker app, which registers the device with Entra.

## Configuration

### 1. App protection policy: `APP-iOS-BYOD-Lab`

**Apps > Protection > Create policy > iOS/iPadOS**

**Target apps:** Microsoft Edge only. My work account already uses Outlook and Teams on the same phone, and each app allows only one managed work account, so the lab stayed in a separate app.

| Data protection | Value |
|---|---|
| Backup org data to iTunes and iCloud backups | Block |
| Send org data to other apps | Policy managed apps |
| Restrict cut, copy, and paste between other apps | Policy managed apps |
| Save copies of org data | Block |
| Print org data | Block |

| Access requirements | Value |
|---|---|
| PIN for access | Require |
| PIN type / Simple PIN / Minimum length | Numeric / Block / 6 |
| Touch ID / Face ID instead of PIN | Allow |
| Recheck access requirements after | 30 minutes |

| Conditional launch | Value |
|---|---|
| Jailbroken/rooted devices | Block access |
| Min OS version | 17.0 (Warn) |
| Others | Defaults |

**Assigned to:** `UG-Dept-IT` (user group).

### 2. Conditional Access: `CA-Require-APP-Mobile` (Report-only)

| Setting | Value |
|---|---|
| Users | Include `UG-Dept-IT`, exclude `UG-BreakGlass` |
| Target resources | Office 365 |
| Device platforms | iOS, Android |
| Grant | Require app protection policy |
| State | **Report-only** |

`CA-Require-Compliant-Device` ([topic 7](07-conditional-access.md)) already excludes iOS, Android, macOS and Linux, so an unenrolled phone isn't blocked by it. That left mobile with no device-based protection, which is the gap this policy covers.

## Verification

**Policy applied:** after signing in to Edge on the iPhone as the test user, Edge showed *"Your organization is now protecting its data in this app"*, restarted, and asked for a 6-digit PIN.

| Test | Result |
|---|---|
| Copy text from the Edge **work** profile (Outlook on the web), paste into Apple Notes | **Blocked** |
| Copy text from the Edge **personal** profile, paste into Notes | Pasted normally |
| App PIN on launch | Required, Face ID allowed |

**Conditional Access (report-only):** sign-in logs > the iOS sign-in > **Report-only** tab:
- `CA-Require-APP-Mobile`: **Report-only: Failure**
- Resource *Office 365 Exchange Online* and platform *iOS*: matched
- **Device: Unknown**, Client app: **Browser**

If the policy had been **On**, this sign-in would have been **blocked**. The phone isn't registered with the lab tenant through Authenticator, so Entra can't verify that the request came from protected Edge. I skipped registration on purpose, because the phone is already registered with my work tenant.

**Selective wipe:** created an app selective wipe request for the test user and the iPhone. It stayed **Pending** until Edge checked in again (the Intune reporting delay), then showed **Completed**, and the work profile was removed from Edge. The user could sign back in and be protected again.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Signed in to Edge as the test user, but no "organization is protecting its data" message and no PIN prompt. Intune showed Edge as **Not checked in** | Edge had previously been signed in with a work account from **another tenant**. Its old app protection registration stayed behind after signing out, so Edge couldn't register with the lab tenant | Deleted and reinstalled Edge, then signed in with the lab account first. The policy applied right away |
| Saving the CA policy failed: *"MAM policy can only be applied to Android, iOS or Windows client platforms"* | The report-only warning defaults to **"Exclude device platforms macOS, iOS, Android, and Linux"**, which removed the policy's only target platforms | Chose **"Proceed with selected configuration"** |
| Report-only tab showed `CA-Require-Compliant-Device` and `CA-Require-MFA-Admins` too | Both had been left in **Report-only** by mistake, so neither was enforcing anything | Set both back to **On** (break-glass excluded). Check the **State** column, because report-only enforces nothing |
| Intune status still "Not checked in" after the policy was clearly working on the phone | Reporting runs behind enforcement | Waited. The phone enforces before the report updates |

## Takeaways

- **MAM for BYOD, MDM for company devices.** MAM protects the data without taking over the phone.
- App protection policies follow the **work account in the app**. Personal data in the same app stays personal.
- **One managed work account per app.** Test on an app that isn't already managed by another tenant.
- **Report-only first.** It showed that enforcing "Require app protection policy" would block every iPhone not registered through Authenticator, without breaking anything. In production you'd roll out Authenticator registration before switching it on.
- Selective wipe removes work data only, and the user can sign back in and be protected again.
