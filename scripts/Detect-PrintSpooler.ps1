# Remediation detection script.
# Exit 1 = issue found (Print Spooler running or not disabled) -> Intune runs the remediation script.
# Exit 0 = compliant (Spooler stopped and disabled).

$svc = Get-Service -Name Spooler -ErrorAction SilentlyContinue

if ($null -eq $svc) {
    Write-Output "Spooler service not present"
    exit 0
}

if ($svc.Status -eq 'Running' -or $svc.StartType -ne 'Disabled') {
    Write-Output "Spooler is $($svc.Status), start type $($svc.StartType)"
    exit 1
}

Write-Output "Spooler stopped and disabled"
exit 0
