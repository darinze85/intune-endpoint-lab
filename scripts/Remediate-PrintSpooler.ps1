# Remediation script: stops and disables the Print Spooler service.
# Security hardening for devices that don't need to print (PrintNightmare-class vulnerabilities).

try {
    Stop-Service -Name Spooler -Force -ErrorAction Stop
    Set-Service -Name Spooler -StartupType Disabled -ErrorAction Stop
    Write-Output "Spooler stopped and disabled"
    exit 0
}
catch {
    Write-Output "Remediation failed: $($_.Exception.Message)"
    exit 1
}
