# 07: Conditional Access with Compliance

Using the device compliance state from Intune to control access to Microsoft 365, and requiring MFA for admins: a break-glass safety net, a report-only rollout, then enforcement.

## Concepts

**What Conditional Access does:** it evaluates each sign-in with an if/then rule. *If* this user signs in to this app under these conditions, *then* grant access, require something (MFA, a compliant device), or block. Compliance (topic 4) produces the signal; Conditional Access enforces it.

**Licensing:** Conditional Access requires Entra ID P1, which is included in Microsoft 365 E5 and Business Premium.

**Security defaults vs Conditional Access:** security defaults are Microsoft's free, one-size-fits-all baseline (MFA registration, MFA for admins, blocking legacy authentication). They can't run alongside Conditional Access, so they have to be turned off before a policy can be switched **On**. The protections they gave you, especially MFA for admins, need to be rebuilt as Conditional Access policies (section 4).

**Break-glass accounts:** an emergency admin account that's excluded from every Conditional Access policy, so a misconfigured policy can't lock everyone out of the tenant.
- It's separate from your daily admin account.
- It's cloud-only, on the `onmicrosoft.com` domain, so it still works if the custom domain has problems.
- It has a long random password stored outside the tenant, and its sign-ins should be rare and reviewed.

**Report-only mode:** the policy evaluates every sign-in and logs what it *would* have done, without blocking anyone. It's the safe way to test a policy before enforcing it.

**What If:** a tool that predicts which policies would apply to a given user, app, client app and platform, and explains *why* a policy would be skipped. It's a prediction; the sign-in logs are the record.

## Configuration

### 1. Break-glass account and group

- **Account:** `bg_admin`. Cloud-only, on the `onmicrosoft.com` domain, **Global Administrator**, no license, with a long random password stored outside the tenant.
- **Group:** `UG-BreakGlass`, an assigned group containing `bg_admin`, used as the exclusion on every Conditional Access policy.

### 2. Require a compliant device: `CA-Require-Compliant-Device`

**Entra admin center > Entra ID > Conditional Access > Policies > New policy**

| Setting | Value |
|---|---|
| Users | Include **All users** · Exclude `UG-BreakGlass` and the daily admin account |
| Target resources | All resources |
| Conditions > Device platforms | **Any device**, with nothing excluded (see troubleshooting). *By topic 13 the policy again excluded Android, iOS, macOS and Linux, so it enforces on Windows only. See the last troubleshooting row* |
| Grant | Grant access · **Require device to be marked as compliant** |
| Enable policy | **Report-only** first, then **On** |

### 3. Turn off security defaults

**Entra ID > Overview > Properties > Manage security defaults > Disabled** (reason: using Conditional Access). Then switch the policy to **On**.

### 4. Require MFA for admins: `CA-Require-MFA-Admins`

This replaces the admin MFA requirement that security defaults used to provide. Before creating it, I confirmed the admin account already had an MFA method registered, with `bg_admin` as the way back in if anything went wrong.

| Setting | Value |
|---|---|
| Users | Include **Directory roles**: Global Administrator, Intune Administrator, Security Administrator, Conditional Access Administrator · Exclude `UG-BreakGlass` |
| Target resources | All resources |
| Grant | Grant access · **Require multifactor authentication** |
| Enable policy | **Report-only** first, then **On** |

Targeting **directory roles** instead of named users means anyone who's later given one of these roles is covered automatically.

## Verification

**Compliant device policy, report-only phase (sign-in logs)**
- Signed in as `daniel@blanny.us` on `AQABA` (Outlook on the web). On the sign-in's **Report-only** tab, the policy showed **Success**, because the device was compliant.
- Windows token sign-ins showed up under **User sign-ins (non-interactive)**, not the default interactive tab.

**What If** (**Conditional Access > Policies > What If**)
- User `daniel@blanny.us`, app **Microsoft Graph**, client app **Browser**, platform **Windows**: `CA-Require-Compliant-Device` was listed under **Policies that will apply**, with the grant control **Require device to be marked as compliant**.
- Same test with platform **macOS**, after fixing the platform exclusion: the policy applied as well.
- Admin account, **Microsoft Graph**, **Browser**, **Windows**: `CA-Require-MFA-Admins` was listed under **Policies that will apply**, with the grant control **Require multifactor authentication** and state **On**.

**Enforced phase**
- **Compliant Windows device (`AQABA`):** `daniel@blanny.us` signed in to Outlook on the web normally.
- **Unmanaged Mac (private browser window):** blocked with **"Set up your device to get access"**, which asks the user to enroll the device before they can reach email and data.
- **Admin sign-in (private browser window):** prompted for MFA with `CA-Require-MFA-Admins` on.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| No sign-ins for the test user in the logs | Windows signs in with tokens in the background, which are logged as non-interactive | Checked the **User sign-ins (non-interactive)** tab |
| Mac sign-in showed **Not applicable** in report-only | The policy's **Device platforms** condition read "Any device" in the summary, but its **Exclude** tab listed Android, iOS, macOS and Linux | Opened **Conditions > Device platforms**, cleared the exclusions, and saved. What If then showed the policy applying to macOS |
| What If returned **Will not apply** with the reason **Device platform** | The same platform exclusion | Same fix. What If's skip reason pointed straight at it |
| Later (topic 13) the policy again listed **Android, iOS, macOS and Linux** as excluded | Not confirmed. The most likely cause is the **report-only** warning, whose default option is *"Exclude device platforms macOS, iOS, Android, and Linux from this policy"*, which is applied when a policy is switched to report-only | Left as is: the policy enforces on Windows and doesn't block unenrolled phones. After switching any policy to report-only, check **Conditions > Device platforms** |
| Policy couldn't be switched to **On** | Security defaults were still on | Turned off security defaults |
| Couldn't find Exchange Online in What If's app list | Searching "Exchange" brought up **Exchange RBAC**, an admin app | Used **Microsoft Graph** instead. The policies target all resources, so any app works for the test |
| An enforced sign-in didn't show up in the logs right away | Sign-in logs can take 10–15 minutes to appear | Used **What If** for an immediate answer and checked the logs later |
| Mac showed a generic "Something went wrong" while macOS was still excluded | Not this policy, since macOS was excluded at the time | Ignored it. The real block page only appeared after the exclusion was removed |
| An MFA prompt during report-only didn't prove the MFA policy worked | Admins can be prompted for MFA for other reasons, and report-only never enforces anything | Confirmed with What If and the policy state instead of the prompt alone |

## Takeaways

- Set up a break-glass account and exclusion group **before** building any Conditional Access policy.
- Run new policies in **report-only** first and read the results in the sign-in logs.
- Don't trust a condition's summary line. Open its **Include** and **Exclude** tabs, which is where the macOS exclusion was hiding.
- **What If** is the fastest troubleshooting tool. It answers immediately and tells you *why* a policy was skipped.
- Turning off security defaults removes their protections. Replace them right away, starting with MFA for admin roles.
