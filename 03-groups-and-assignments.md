# 03: Groups and Assignments

Targeting policies and apps to the right devices and users with dynamic groups, assignment filters, and exclusions.

## Concepts

**Assigned vs dynamic groups**

| Type | Membership | Best for |
|---|---|---|
| Assigned | Added by hand | Small or pilot groups, exclusion lists |
| Dynamic | Calculated from a rule on user or device properties | Scaling policy automatically as devices enroll |

**User vs device targeting**
- **Device groups:** the policy applies to the device no matter who signs in. Good for security and configuration settings.
- **User groups:** the policy follows the user to every device they enroll. Required for **Available** apps in Company Portal.

**Assignment intents for apps:** **Required** (installs automatically) · **Available** (user installs it from Company Portal) · **Uninstall** (removes it).

**Assignment filters:** narrow an existing group assignment at check-in time based on device properties (OS, ownership, model) without creating a new group. Filters apply immediately, while dynamic groups can take minutes to update their membership.

**Conflict rules**
- **Exclude beats include.** If a user or device is in both, it's excluded.
- Don't mix group types across include and exclude. Excluding a *user* group from a *device* group assignment, or the reverse, gives results you can't predict.

**Ownership values differ by feature**

| Where | Property | Corporate value |
|---|---|---|
| Entra dynamic group rule | `device.deviceOwnership` | `"Company"` |
| Intune assignment filter | `device.deviceOwnership` | `"Corporate"` |

## Configuration

### 1. Dynamic device group

**Entra admin center > Groups > New group**, with membership type **Dynamic Device**:

- **Name:** `DG-Windows-Corporate`
- **Rule:**
  ```
  (device.deviceOSType -eq "Windows") -and (device.deviceOwnership -eq "Company")
  ```

### 2. Dynamic user group

**Entra admin center > Groups > New group**, with membership type **Dynamic User**:

- **Name:** `UG-Dept-IT`
- **Rule:**
  ```
  (user.department -eq "IT")
  ```
- Any user whose **Department** property is set to `IT` joins automatically. It's the main **include** target for user-based assignments, such as PowerToys.

### 3. Assignment filter

**Intune > Tenant administration > Filters > Create** (platform: Windows):

```
(device.deviceOwnership -eq "Corporate")
```

Used as **Include filtered devices** on assignments to keep policies off personal devices.

### 4. Exclusion group

- **Name:** `UG-Exclude-PowerToys`
- An assigned **user** group, added under **Excluded groups** on the PowerToys assignment.
- It's a user group to match the user-group include (`UG-Dept-IT`). Include and exclude are the same type, so the result is predictable.

### 5. Removing an app

Excluding the user stops Intune from managing PowerToys, but it **doesn't uninstall it**. To remove it, PowerToys was assigned with the **Uninstall** intent, and it was removed from `AQABA`.

## Verification

- `DG-Windows-Corporate`, `UG-Dept-IT`, and `UG-Exclude-PowerToys` all showed the expected members under **Members**. `AQABA` joined `DG-Windows-Corporate` automatically after its rule processed.
- The PowerToys **Device install status** reflected each change on `AQABA`: installed when included, no longer managed when excluded, and removed after the Uninstall assignment.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Dynamic group showed no members right away | Membership processing takes time | Waited, or checked **Validate rules** against the device |
| Rule written with `"Corporate"` matched nothing | Entra uses `"Company"`; only filters use `"Corporate"` | Used the right value for each feature |
| PowerToys stayed on the device after the user was excluded | Exclusion stops management; it doesn't remove the app | Assigned it with the **Uninstall** intent |

## Takeaways

- Use dynamic device groups for anything that should scale, and assigned groups for pilots and exclusions.
- Filters are the quick way to narrow a broad assignment without creating more groups.
- Plan the include and exclude design up front. Exclude always wins, and mixing user and device groups across include and exclude is unreliable.
- Removing an app is a deliberate action (the Uninstall intent), not a side effect of excluding someone.
