# 12: Endpoint Privilege Management (EPM)

Removing standing admin rights from a user and letting them elevate specific approved apps instead: an elevation settings policy, an elevation rules policy, and the support-approval workflow tested end to end on the Autopilot VM.

## Concepts

EPM lets a standard user run approved tasks with admin rights, so nobody needs permanent local admin. The elevated process runs under a temporary **virtual admin account**, so the user never becomes an admin and never learns an admin password.

| Policy | What it does |
|---|---|
| **Elevation settings** | Turns the EPM agent on and sets the **default elevation response** for files no rule covers: deny, user confirmed, or support approved |
| **Elevation rules** | Lists approved files and how each is elevated |

| Elevation type | What the user sees |
|---|---|
| Automatic | Runs elevated with no prompt |
| User confirmed | Confirms (optionally with a business justification and identity check), then runs |
| Support approved | Submits a request. IT approves it in Intune, then the user can run it |
| Deny | Blocked |

**Matching a file in a rule:** by file name plus **file hash** (one exact version) and/or **publisher certificate** (any version signed by that vendor). Certificate rules survive app updates, but the certificate eventually expires. Hash rules break on every new version.

**Licensing:** EPM is part of the Intune Suite, included in Microsoft 365 E5 from July 2026.

## Configuration

Both policies are assigned to `DG-Autopilot-Lab` only. The test user is a standard user on the VM.

### 1. Elevation settings: `EPM-Settings-Lab`

| Setting | Value |
|---|---|
| Endpoint Privilege Management | Enabled |
| Default elevation response | **Require support approval** |
| Send elevation data for reporting | Yes (diagnostic data and all endpoint elevations) |

### 2. Elevation rules: `EPM-Rules-Lab`

| Field | Value |
|---|---|
| Rule name | `Allow VLC install` |
| Elevation type | User confirmed, business justification required |
| Child process behavior | Require rule to elevate |
| File name | `vlc-3.0.24-win64.exe` |
| File hash | SHA256 of the installer (`Get-FileHash`) |
| Signature source | Not configured (hash only) |

The installer was signed by VideoLAN (`Get-AuthenticodeSignature` returned Valid). A certificate rule would be the production choice, because it keeps working across versions.

### 3. Making the test user a standard user

The test user held **Global Administrator**, which automatically makes someone a local admin on every Entra-joined device. EPM has nothing to restrict for an admin, so the role was removed, followed by a restart so the VM issued a new sign-in without admin rights.

## Verification

| Check | Result |
|---|---|
| `whoami /groups` as the test user | Medium mandatory level, `BUILTIN\Users`, not an admin |
| Right-click the installer > **Run with elevated access** | EPM dialog: *Request to open this app as administrator?*, showing **Verified publisher: VideoLAN** and a business justification box |
| Submit the request | *Request sent*. Appeared in **Endpoint security > Endpoint Privilege Management > Elevation requests** as **Pending**, with the file hash matching the installer |
| Approve in Intune | Elevated access for 24 hours |
| Run the installer again | Ran elevated. The user stayed a standard user |

**Rule policy status:** `EPM-Rules-Lab` showed zero devices checked in, so the rule never reached the VM and the **default response** (support approval) handled the request. The *user confirmed* rule was built but not verified in this lab. What was tested is the default-deny path and the approval workflow.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Test user could elevate before EPM was configured | Global Administrator makes the user a local admin on all Entra-joined devices | Removed the role. EPM only matters for standard users |
| `whoami /groups` still showed `BUILTIN\Administrators` after removing the role | Group membership is fixed at sign-in, and a cached sign-in kept the old rights | Restarted the VM and signed in again |
| Hyper-V Enhanced Session failed: *you need the right to sign in through Remote Desktop Services* | Enhanced Session uses RDP, and only admins and Remote Desktop Users can sign in that way | Used a basic session. Alternative: add the user to Remote Desktop Users with an Account protection > Local user group membership policy (**Add (Update)**, never Replace) |
| Settings policy showed **Succeeded** but the agent never installed | The tenant had no EPM license (the E5 trial SKU didn't include it, and the standalone add-on said *not eligible*) | Added an Intune Suite trial license. The agent arrived hours later |
| Rules policy showed all zeros, and the default response applied instead of the rule | The policy had not been delivered to the device | Check **Assignments** and device sync before assuming a rule is wrong |
| `Get-Service` filtered on "EPM" returned nothing even though the agent worked | The service's display name doesn't contain "EPM" | Use the elevation dialog and the elevation report as evidence instead |

## Takeaways

- Global Administrator means local admin everywhere. Test EPM with a genuinely standard user.
- A policy showing **Succeeded** doesn't mean the feature works. License and agent install are separate.
- The **default elevation response** is your safety net for anything without a rule.
- Certificate rules survive updates but expire. Hash rules break on every version.
- Check assignments and status counts on every policy before troubleshooting the rule itself.
