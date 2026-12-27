param(
  [string]$Distro = "Ubuntu-24.04",
  [string]$HardwareId = "10c4:ea60",
  [string]$RepoPath = "~/smarthome",
  [string]$OpsDir = "$env:LOCALAPPDATA\smarthome-ops"
)

$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $OpsDir | Out-Null

Copy-Item -Force (Join-Path $PSScriptRoot "attach-zigbee.ps1") (Join-Path $OpsDir "attach-zigbee.ps1")
Copy-Item -Force (Join-Path $PSScriptRoot "start-smarthome.ps1") (Join-Path $OpsDir "start-smarthome.ps1")

$startScript = Join-Path $OpsDir "start-smarthome.ps1"
$startupDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup"
$lnkPath = Join-Path $startupDir "SmartHome.lnk"

$sh = New-Object -ComObject WScript.Shell
$sc = $sh.CreateShortcut($lnkPath)
$sc.TargetPath = "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe"
$sc.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$startScript`" -Distro `"$Distro`" -HardwareId `"$HardwareId`" -RepoPath `"$RepoPath`" -LogDir `"$OpsDir`""
$sc.WorkingDirectory = $OpsDir
$sc.Description = "Auto-start SmartHome WSL2 stack on Windows logon"
$sc.Save()

Write-Host "Installed SmartHome.lnk -> $startScript"
Write-Host "Boot logs will be written to: $OpsDir\boot.log"
