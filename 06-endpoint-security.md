# 06: Security Baselines and Endpoint Security

Managing Microsoft Defender Antivirus, onboarding to Defender for Endpoint, configuring Windows Firewall, and reviewing the Windows security baseline, all from Intune's Endpoint security node.

## Concepts

**Defender Antivirus vs Defender for Endpoint**

| | Defender Antivirus | Defender for Endpoint (EDR) |
|---|---|---|
| Role | **Prevention**: blocks known threats on the device | **Detection and response**: records device behavior and lets the security team investigate and act |
| Where it lives | Built into Windows | The Sense sensor on the device, plus the Defender portal |
| What you get | Real-time protection, cloud lookups, quarantine | Alerts, device timeline, advanced hunting, response actions (such as isolating a device) |

Incident response is the *process* a security team follows; Defender for Endpoint is one of the *tools* it uses. An **incident** in the portal is a group of related alerts.

**Licensing:** Microsoft 365 E5 includes Defender for Endpoint P2. Business Premium includes Defender for Business instead.

**Windows Firewall policy vs Firewall Rules policy**
- **Windows Firewall:** the overall configuration, such as turning the firewall on for each network profile.
- **Windows Firewall Rules:** specific allow and block rules, such as for a port, program, or protocol.

| Network profile | Used for | Trust level |
|---|---|---|
| Domain | Networks where a domain controller is reachable | Highest |
| Private | Home or trusted networks | Medium |
| Public | Open Wi-Fi, such as coffee shops | Lowest, and the strictest rules |

**Security baselines:** a preconfigured set of Microsoft-recommended security settings, packaged as one profile.
- **Versions:** old baseline profiles don't upgrade on their own.
- **Conflicts:** overlapping settings with different values show as **Conflict**, and neither value applies.
- **Leftover settings:** unassigning a baseline doesn't always undo its settings on the device ("tattooing"). This is why baselines are tested on a pilot group first.

## Configuration

### 1. Connect Defender for Endpoint to Intune

1. Open **security.microsoft.com**. The first visit starts provisioning, which can take a few hours.
2. **Defender > Settings > Endpoints > Optional features** (formerly "Advanced features"): turn on **Microsoft Intune connection**.
3. **Intune > Endpoint security > Microsoft Defender for Endpoint**: turn on **Connect Windows devices to Microsoft Defender for Endpoint**. The connector shows **Enabled**.

### 2. Antivirus policy: `ES-AV-Windows`

**Endpoint security > Antivirus > Windows > Microsoft Defender Antivirus**: real-time protection, cloud-delivered protection, and tamper protection turned on. Assigned to `DG-Windows-Corporate`.

### 3. EDR onboarding policy: `ES-EDR-Onboarding`

**Endpoint security > Endpoint detection and response > Windows**: onboarding package type **Auto from connector**, so there's no package to download or paste. Assigned to `DG-Windows-Corporate`.

### 4. Windows Firewall

- **`ES-FW-Windows`** (Windows Firewall): firewall on for the Domain, Private and Public profiles.
- **`ES-FW-Rules-AllowPing`** (Windows Firewall Rules): an inbound rule allowing ICMPv4 echo requests (ping), so the device can be pinged from the admin workstation.

Both are assigned to `DG-Windows-Corporate`.

### 5. BitLocker: deliberately skipped

`AQABA` is a personal laptop in a temporary lab, so I didn't deploy a BitLocker policy. Windows 11's automatic device encryption already covered the compliance encryption check (topic 4). The recovery key was backed up separately.

### 6. Windows security baseline: `ES-Baseline-Windows`

- Created from **Security baselines > Security Baseline for Windows**, keeping Microsoft's default values.
- This baseline version had no BitLocker or encryption settings. Its **Data Protection** category covers other protections, such as blocking direct memory access from external devices.
- **Created and reviewed, but not assigned**, to avoid leaving settings on a personal device.
- **Overlap check:** the baseline and `CFG-Win-Corporate-Baseline` both set **Interactive logon: Machine inactivity limit** to `900` seconds. Matching values wouldn't conflict, but two profiles owning one setting is exactly what turns into a conflict later when someone changes one of them.

## Verification

**On the device (PowerShell):**

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows Advanced Threat Protection\Status" | Select-Object OnboardingState
Get-Service -Name Sense | Select-Object Status, StartType
Get-MpComputerStatus | Select-Object AMRunningMode, RealTimeProtectionEnabled, IsTamperProtected
```

- `OnboardingState` returned **1** (onboarded). Reading HKLM doesn't need an admin prompt.
- `AQABA` appeared in the Defender portal under **Assets > Devices**.
- **EICAR test:** saved the standard EICAR test string as a text file. Defender Antivirus quarantined it immediately, and the alert appeared in the Defender portal.
- **Firewall:** with `ES-FW-Rules-AllowPing` in place, `AQABA` answered pings from the Mac. After the device was removed from the rule's assignment, the pings timed out, which confirms the rule was what allowed them.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Couldn't find "Advanced features" in the Defender portal | Renamed to **Optional features** | **Settings > Endpoints > Optional features** |
| `ES-EDR-Onboarding` stuck on **Pending**; `OnboardingState` blank | New Endpoint security policies take 30–60 minutes to arrive | Confirmed the sync had succeeded, then waited without syncing again |
| Connector showed "last synchronized over an hour ago" | That's the connector's own heartbeat, not the device's status | Ignored it; **Enabled** is the status that matters |
| EICAR alert missing from the portal | The default priority filter on **Cases** hides low-priority alerts | Removed the priority score filter |
| Ping timed out after a firewall change | The device was no longer covered by the ICMP allow rule | Expected result; it confirmed the rule worked |

## Takeaways

- Antivirus prevents, EDR detects and responds, and incident response is the process that uses both.
- "Auto from connector" removes the manual work of downloading and replacing onboarding packages.
- An alert that seems to be "missing" is often hidden by a portal filter. Check the filters before assuming detection failed.
- Treat a security baseline like a production change: review it, check for overlap, and pilot it before assigning it broadly.
- **Exit plan for the lab:** run the Defender offboarding package before cancelling the licenses, so the device isn't left half-onboarded.
