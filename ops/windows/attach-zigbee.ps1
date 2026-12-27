param(
  [string]$HardwareId = "10c4:ea60",
  [int]$Retries = 10,
  [int]$DelaySeconds = 2
)

$ErrorActionPreference = "Continue"
$usbipd = if (Get-Command usbipd -ErrorAction SilentlyContinue) {
  "usbipd"
} elseif (Test-Path "C:\Program Files\usbipd-win\usbipd.exe") {
  "C:\Program Files\usbipd-win\usbipd.exe"
} else {
  throw "usbipd-win not found."
}

for ($i = 1; $i -le $Retries; $i++) {
  $list = (& $usbipd list) -join "`n"
  if ($list -match "(?im)^.*$([regex]::Escape($HardwareId)).*Attached") {
    Write-Host "Zigbee dongle ($HardwareId) already attached to WSL."
    exit 0
  }

  $output = & $usbipd attach --wsl --hardware-id $HardwareId 2>&1
  $code = $LASTEXITCODE
  if ($output) { $output | ForEach-Object { Write-Host $_ } }
  if ($code -eq 0) {
    Write-Host "Zigbee dongle ($HardwareId) attached to WSL."
    exit 0
  }
  Start-Sleep -Seconds $DelaySeconds
}

throw "Failed to attach Zigbee dongle ($HardwareId) after $Retries attempts."
