# 05: Configuration Profiles

Pushing settings to Windows devices with the Settings Catalog and templates: a corporate baseline, Edge browser settings, and hiding Settings pages.

## Concepts

**Settings Catalog vs templates**

| | Settings Catalog | Templates |
|---|---|---|
| What it is | A searchable list of every setting Windows and Edge expose through MDM | Prebuilt profiles grouped by scenario (device restrictions, Wi-Fi, VPN) |
| Coverage | Largest and newest; new settings appear here first | Smaller; some older settings exist only here |
| When to use it | The default for most configuration | Scenarios the Catalog doesn't cover, such as Wi-Fi, VPN and certificates |

**Mandatory vs Recommended (Edge):** a **Mandatory** policy locks the setting so the user can't change it. A **Recommended** policy sets the default, but the user can change it. `edge://policy` shows each policy, its level, and its **Source**. For Intune-delivered policies, the source is **Platform**.

**Conflicts:** if two profiles assigned to the same device set the same setting to different values, Intune applies neither one and reports **Conflict**. Fix it by making one profile the single owner of that setting. Grouping related settings into a few clearly named profiles, as below, makes conflicts less likely.

## Configuration

All three profiles are assigned to `DG-Windows-Corporate`.

### 1. `CFG-Win-Corporate-Baseline`

General Windows hardening and cleanup, in one profile.

| Setting | Value | Purpose |
|---|---|---|
| Interactive logon: **Machine inactivity limit** | `900` seconds (15 minutes) | Locks an unattended device |
| **Microsoft Defender SmartScreen** for apps and files | On | Warns before running unrecognized downloads |
| **Turn off Microsoft consumer experiences** | Enabled | Stops suggested apps and consumer promotions from installing on corporate devices |

**Not set:** "Prevent bypassing SmartScreen prompts". I left it off on purpose so users can still click through a warning on a personal device.

### 2. `CFG-Edge-Startup`

- **Settings Catalog > Microsoft Edge:** action on startup and the URLs to open on startup, set to `https://blanny.us`
- **Level:** **Recommended**. The user can change it, which was intentional, since this is a personal device.

### 3. `CFG-Win-SettingsPages`

- **Settings Catalog > Settings > Page Visibility List:**
  ```
  hide:gaming-gamebar;gaming-gamedvr;gaming-gamemode;gaming-fullscreen
  ```
- `gaming-fullscreen` hides the newer **Xbox mode** page, which isn't covered by older guides.

### Deliberately skipped

- **Camera block.** `AQABA` uses Windows Hello facial recognition to sign in, and blocking the camera would break it. A reminder to check what a restriction affects before deploying it.

## Verification

- **Edge:** `edge://policy` on `AQABA` listed the startup policy with level **Recommended** and source **Platform**. Edge opened `blanny.us` at launch, and the setting could still be changed by the user, as expected.
- **Settings app:** the Gaming pages were gone from **Settings** once `CFG-Win-SettingsPages` arrived.
- **Screen lock:** the device locked after 15 minutes idle.
- **Intune:** each profile showed **Succeeded** under **Device status** for `AQABA`.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Profile never reached the device | It wasn't assigned to any group | Assigned it to `DG-Windows-Corporate` |
| Template-based gaming restriction showed Succeeded, but the page was still visible | The template setting doesn't control the Settings app pages | Used the Settings Catalog **Page Visibility List** instead |
| Gaming page still showing after the first list | Windows added a new **Xbox mode** page | Added `gaming-fullscreen` to the list |
| Sync failed with `0x801901ad` | Throttling (HTTP 429) from syncing too often | Waited 15–30 minutes before syncing again |
| Expected `edge://policy` to show "MDM" as the source | Edge labels policies delivered through Windows MDM as **Platform** | Used the policy level (Mandatory or Recommended) to confirm the setting |

## Takeaways

- Start with the Settings Catalog. Use templates only for scenarios the Catalog doesn't cover.
- "Succeeded" in Intune means the device accepted the setting, not that it had the effect you expected. Check the result on the device.
- Choose **Mandatory** or **Recommended** on purpose: lock what has to be enforced, and suggest what users can change.
- Consistent profile names (`CFG-<platform>-<purpose>`) make it obvious which profile owns which setting.
- Syncing repeatedly causes throttling. One sync, then wait.
