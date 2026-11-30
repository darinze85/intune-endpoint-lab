# Platform script: proves a one-time Intune PowerShell script ran on the device.
# Runs as SYSTEM. Writes a marker log under C:\ProgramData\IntuneLab.

$path = "C:\ProgramData\IntuneLab"
New-Item -ItemType Directory -Path $path -Force | Out-Null
"Platform script ran on $env:COMPUTERNAME at $(Get-Date -Format s)" | Out-File -FilePath "$path\platform-script.log" -Append
