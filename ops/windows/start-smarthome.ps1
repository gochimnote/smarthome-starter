param(
  [string]$Distro = "Ubuntu-24.04",
  [string]$HardwareId = "10c4:ea60",
  [string]$RepoPath = "~/smarthome",
  [string]$LogDir = "$env:LOCALAPPDATA\smarthome-ops"
)

$ErrorActionPreference = "Continue"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$logFile = Join-Path $LogDir "boot.log"

function Write-Log($msg) {
  "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $msg" | Out-File -FilePath $logFile -Append -Encoding utf8
}

function Invoke-NativeLogged([string]$Label, [scriptblock]$Command) {
  $output = & $Command 2>&1 | ForEach-Object { "$_" }
  $exitCode = $LASTEXITCODE
  foreach ($line in $output) {
    if ($line.Trim()) {
      Write-Log "  [$Label] $line"
    }
  }
  if ($exitCode -ne 0) {
    Write-Log "WARN: $Label exited with code $exitCode"
  }
}

Write-Log "=== SmartHome boot sequence started ==="

Invoke-NativeLogged "wsl-wake" { wsl.exe -d $Distro --exec /bin/true }
Start-Sleep -Seconds 3
Write-Log "WSL distro woken up."

if ($HardwareId) {
  $attachScript = Join-Path $PSScriptRoot "attach-zigbee.ps1"
  try {
    Invoke-NativeLogged "usbipd" { & $attachScript -HardwareId $HardwareId }
    Write-Log "Zigbee dongle attach finished."
  } catch {
    Write-Log "WARN: Zigbee attach failed: $($_.Exception.Message)"
  }
}

Invoke-NativeLogged "boot-up" { wsl.exe -d $Distro -- bash -lc "cd $RepoPath && ./scripts/boot-up.sh" }
Write-Log "=== SmartHome boot sequence finished ==="
