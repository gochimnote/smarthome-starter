param(
  [int]$IdleMinutes = 15,
  [int]$WindowStartHour = 0,
  [int]$WindowEndHour = 6,
  [ValidateSet("Hibernate", "Sleep")]
  [string]$Mode = "Hibernate",
  [string]$Distro = "Ubuntu-24.04",
  [string]$HardwareId = "10c4:ea60",
  [string]$RepoPath = "~/smarthome",
  [string]$LogDir = "$env:LOCALAPPDATA\smarthome-ops",
  [switch]$Force
)

$ErrorActionPreference = "Continue"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$logFile = Join-Path $LogDir "power.log"

function Write-Log([string]$msg) {
  "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') [SLEEP] $msg" | Out-File -FilePath $logFile -Append -Encoding utf8
}

function Get-UserIdleSeconds {
  if (-not ("SmartHomeIdleCheck" -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class SmartHomeIdleCheck {
    [StructLayout(LayoutKind.Sequential)]
    struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }
    [DllImport("user32.dll")]
    static extern bool GetLastInputInfo(ref LASTINPUTINFO plii);
    public static double GetIdleSeconds() {
        LASTINPUTINFO lii = new LASTINPUTINFO();
        lii.cbSize = (uint)Marshal.SizeOf(typeof(LASTINPUTINFO));
        if (!GetLastInputInfo(ref lii)) return -1;
        uint diff = unchecked((uint)Environment.TickCount - lii.dwTime);
        return diff / 1000.0;
    }
}
"@
  }
  return [SmartHomeIdleCheck]::GetIdleSeconds()
}

$now = Get-Date
if (-not $Force) {
  if ($now.Hour -lt $WindowStartHour -or $now.Hour -ge $WindowEndHour) {
    Write-Log "Outside quiet window (${WindowStartHour}:00-${WindowEndHour}:00). Skipping."
    exit 0
  }

  $idleSeconds = [math]::Round((Get-UserIdleSeconds), 1)
  $thresholdSeconds = $IdleMinutes * 60
  if ($idleSeconds -lt 0) {
    Write-Log "Could not read user idle time. Skipping for safety."
    exit 0
  }
  if ($idleSeconds -lt $thresholdSeconds) {
    Write-Log "User active (idle ${idleSeconds}s < ${thresholdSeconds}s). Skipping."
    exit 0
  }
  Write-Log "Idle guard passed (idle ${idleSeconds}s >= ${thresholdSeconds}s)."
} else {
  Write-Log "Force mode enabled; skipping time window and idle guard."
}

Write-Log "Stopping SmartHome containers cleanly before $Mode..."
$stopOut = & wsl.exe -d $Distro -- bash -lc "cd $RepoPath && docker compose stop" 2>&1 | ForEach-Object { "$_" }
foreach ($line in $stopOut) {
  if ($line.Trim()) { Write-Log "  [docker-stop] $line" }
}

if ($HardwareId) {
  $usbipd = if (Get-Command usbipd -ErrorAction SilentlyContinue) {
    "usbipd"
  } elseif (Test-Path "C:\Program Files\usbipd-win\usbipd.exe") {
    "C:\Program Files\usbipd-win\usbipd.exe"
  } else {
    $null
  }
  if ($usbipd) {
    $detachOut = & $usbipd detach --hardware-id $HardwareId 2>&1 | ForEach-Object { "$_" }
    foreach ($line in $detachOut) {
      if ($line.Trim()) { Write-Log "  [usbipd-detach] $line" }
    }
  }
}

Write-Log "Shutting down WSL2 VM to release Hyper-V vpcivsp before $Mode..."
$wslOut = & wsl.exe --shutdown 2>&1 | ForEach-Object { "$_" }
foreach ($line in $wslOut) {
  if ($line.Trim()) { Write-Log "  [wsl-shutdown] $line" }
}
Start-Sleep -Seconds 3

Write-Log "Entering $Mode now (wake timers enabled)."
Add-Type -AssemblyName System.Windows.Forms
$powerState = if ($Mode -eq "Hibernate") {
  [System.Windows.Forms.PowerState]::Hibernate
} else {
  [System.Windows.Forms.PowerState]::Suspend
}
$ok = [System.Windows.Forms.Application]::SetSuspendState($powerState, $false, $false)
if (-not $ok) {
  Write-Log "WARN: SetSuspendState($Mode) returned False."
  exit 1
}
