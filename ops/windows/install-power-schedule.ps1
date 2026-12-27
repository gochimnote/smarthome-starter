param(
  [string]$Distro = "Ubuntu-24.04",
  [string]$HardwareId = "10c4:ea60",
  [string]$RepoPath = "~/smarthome",
  [string]$OpsDir = "$env:LOCALAPPDATA\smarthome-ops",
  [string]$SleepTime = "00:00",
  [string]$WakeTime = "07:00",
  [int]$IdleMinutes = 15,
  [ValidateSet("Hibernate", "Sleep")]
  [string]$Mode = "Hibernate"
)

$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $OpsDir | Out-Null

foreach ($name in @("attach-zigbee.ps1", "start-smarthome.ps1", "sleep-smarthome.ps1", "wake-smarthome.ps1")) {
  $src = Join-Path $PSScriptRoot $name
  if (Test-Path $src) {
    Copy-Item -Force $src (Join-Path $OpsDir $name)
  }
}

$sleepScript = Join-Path $OpsDir "sleep-smarthome.ps1"
$wakeScript = Join-Path $OpsDir "wake-smarthome.ps1"
if (-not (Test-Path $sleepScript) -or -not (Test-Path $wakeScript)) {
  throw "Required ops scripts not found in $OpsDir."
}

$taskFolder = "\SmartHome\"
$userId = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name

# 1. Nightly sleep task: 00:00..05:45 every 15m, only when user is idle
$sleepArgs = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$sleepScript`" -IdleMinutes $IdleMinutes -Mode $Mode -Distro `"$Distro`" -HardwareId `"$HardwareId`" -RepoPath `"$RepoPath`" -LogDir `"$OpsDir`""
$sleepAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $sleepArgs
$sleepTrigger = New-ScheduledTaskTrigger -Daily -At $SleepTime
$sleepTrigger.Repetition = (New-ScheduledTaskTrigger -Once -At $SleepTime -RepetitionInterval (New-TimeSpan -Minutes 15) -RepetitionDuration (New-TimeSpan -Hours 5 -Minutes 45)).Repetition
$sleepSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable:$false -MultipleInstances IgnoreNew
$sleepPrincipal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited

Register-ScheduledTask -TaskPath $taskFolder -TaskName "PowerSleep" -Action $sleepAction -Trigger $sleepTrigger -Settings $sleepSettings -Principal $sleepPrincipal -Force | Out-Null

# 2. Morning wake task: 07:00 (WakeToRun=true) + System Power-Troubleshooter Event 1 (manual wake recovery)
$wakeArgs = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$wakeScript`" -Distro `"$Distro`" -HardwareId `"$HardwareId`" -RepoPath `"$RepoPath`" -LogDir `"$OpsDir`""
$wakeAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $wakeArgs
$wakeDailyTrigger = New-ScheduledTaskTrigger -Daily -At $WakeTime

$cimClass = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler
$wakeEventTrigger = New-CimInstance -CimClass $cimClass -ClientOnly
$wakeEventTrigger.Subscription = "<QueryList><Query Id='0' Path='System'><Select Path='System'>*[System[Provider[@Name='Microsoft-Windows-Power-Troubleshooter'] and EventID=1]]</Select></Query></QueryList>"
$wakeEventTrigger.Enabled = $true

$wakeSettings = New-ScheduledTaskSettingsSet -WakeToRun -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew
$wakePrincipal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited

Register-ScheduledTask -TaskPath $taskFolder -TaskName "PowerWake" -Action $wakeAction -Trigger @($wakeDailyTrigger, $wakeEventTrigger) -Settings $wakeSettings -Principal $wakePrincipal -Force | Out-Null

Write-Host "Registered tasks under ${taskFolder} (Sleep=$SleepTime, Wake=$WakeTime, Mode=$Mode, Idle=${IdleMinutes}m):"
Get-ScheduledTask -TaskPath $taskFolder | Select-Object TaskName, State, @{n="WakeToRun";e={$_.Settings.WakeToRun}} | Format-Table -AutoSize
