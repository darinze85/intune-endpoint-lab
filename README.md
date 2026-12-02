# Intune Endpoint Lab

A hands-on Microsoft Intune lab I built in a personal Microsoft 365 tenant to learn modern endpoint management, from tenant setup through Graph automation. Each topic has its own notes file covering the concepts, what I configured, how I verified it, and what broke along the way.

## Lab environment

| Component | Details |
|---|---|
| Tenant | Personal Microsoft 365 tenant with custom domain `blanny.us` |
| Licensing | Microsoft 365 E5 (trial) and Microsoft 365 Business Premium |
| Managed device | Windows 11 laptop (`AQABA`), Entra joined and Intune enrolled |
| Admin workstation | MacBook Air (M1): Intune/Entra/Defender portals and Microsoft Graph PowerShell |

## Topics

| # | Topic | Status |
|---|---|---|
| 1 | [Tenant setup](01-tenant-setup.md) | ✅ |
| 2 | [Enrollment](02-enrollment.md) | ✅ |
| 3 | [Groups and assignments](03-groups-and-assignments.md) | ✅ |
| 4 | [Compliance policies](04-compliance.md) | ✅ |
| 5 | [Configuration profiles](05-configuration-profiles.md) | ✅ |
| 6 | [Security baselines and endpoint security](06-endpoint-security.md) | ✅ |
| 7 | [Conditional Access with compliance](07-conditional-access.md) | ✅ |
| 8 | [App deployment](08-app-deployment.md) | ✅ |
| 9 | [Windows Autopilot](09-autopilot.md) | ✅ |
| 10 | [Update management](10-update-management.md) | ✅ |
| 11 | [Scripts and remediations](11-scripts-and-remediations.md) | ✅ |
| 12 | [Endpoint Privilege Management](12-endpoint-privilege-management.md) | ✅ |
| 13 | [App protection (MAM)](13-app-protection-mam.md) | ✅ |
| 14 | [Monitoring and troubleshooting](14-monitoring-and-troubleshooting.md) | ✅ |
| 15 | [Graph automation](15-graph-automation.md) | ✅ |

Identity topics (PIM, SSO, Identity Protection, governance, hybrid identity) are in the companion repo, [entra-identity-lab](https://github.com/darinze85/entra-identity-lab).

## Skills covered

Microsoft Intune · Microsoft Entra ID · Microsoft Defender for Endpoint · Conditional Access · Windows Autopilot · Microsoft Graph PowerShell · Windows 11 management · Endpoint security

## Notes

- This is a personal lab, not a production environment. Some settings were deliberately skipped (for example, BitLocker enforcement on a personal laptop), and each topic says where.
- Every topic file follows the same structure: **Concepts → Configuration → Verification → Troubleshooting → Takeaways**.
