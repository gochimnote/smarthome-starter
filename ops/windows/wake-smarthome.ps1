param(
  [string]$Distro = "Ubuntu-24.04",
  [string]$HardwareId = "10c4:ea60",
  [string]$RepoPath = "~/smarthome",
  [string]$LogDir = "$env:LOCALAPPDATA\smarthome-ops",
  [int]$SettleSeconds = 8,
  [int]$DebounceSeconds = 45
)

$ErrorActionPreference = "Continue"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$logFile = Join-Path $LogDir "power.log"
$lockFile = Join-Path $LogDir ".wake.lock"

function Write-Log([string]$msg) {
  "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') [WAKE] $msg" | Out-File -FilePath $logFile -Append -Encoding utf8
}

$mutex = New-Object System.Threading.Mutex($false, "Local\SmartHomePowerWake")
if (-not $mutex.WaitOne(0)) {
  Write-Log "Another wake instance is already running. Skipping."
  exit 0
}

try {
  if (Test-Path $lockFile) {
    $age = ((Get-Date) - (Get-Item $lockFile).LastWriteTime).TotalSeconds
    if ($age -lt $DebounceSeconds) {
      Write-Log "Duplicate wake trigger within ${DebounceSeconds}s (age=$([math]::Round($age,1))s). Skipping."
      exit 0
    }
  }
  Set-Content -Path $lockFile -Value (Get-Date -Format "o") -Encoding ascii

  Write-Log "=== SmartHome wake sequence started (settling ${SettleSeconds}s) ==="
  Start-Sleep -Seconds $SettleSeconds

  $startScript = Join-Path $PSScriptRoot "start-smarthome.ps1"
  if (Test-Path $startScript) {
    & $startScript -Distro $Distro -HardwareId $HardwareId -RepoPath $RepoPath -LogDir $LogDir
  } else {
    Write-Log "ERROR: $startScript not found."
    exit 1
  }

  $haReady = $false
  for ($i = 1; $i -le 20; $i++) {
    try {
      $resp = Invoke-WebRequest -Uri "http://127.0.0.1:8123/" -UseBasicParsing -TimeoutSec 3
      if ($resp.StatusCode -ge 200 -and $resp.StatusCode -lt 400) {
        Write-Log "Home Assistant reachable (HTTP $($resp.StatusCode))."
        $haReady = $true
        break
      }
    } catch {
      Start-Sleep -Seconds 2
    }
  }
  if (-not $haReady) {
    Write-Log "WARN: Home Assistant did not respond within timeout."
  }

  Write-Log "=== SmartHome wake sequence finished ==="
} finally {
  $mutex.ReleaseMutex()
  $mutex.Dispose()
}
