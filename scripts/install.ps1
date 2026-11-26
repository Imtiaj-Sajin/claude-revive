<#
.SYNOPSIS  Install claude-revive for the current user (no admin needed).
.DESCRIPTION
  - creates config\sessions.json (if missing)
  - marks the control folder as trusted for Claude Code
  - registers the logon task "ClaudeReviveBoot" (runs boot-recover.ps1 30 s after you sign in)
  - (optional) stops the PC from sleeping while plugged in
  Auto-login is NOT set up here: see CLAUDE.md / README (it needs your password, typed by you).
.PARAMETER ControlName  Remote Control name shown in the Claude app. Letters, digits, - and _ only.
.PARAMETER SkipPower    Do not touch power/sleep settings.
#>
param([ValidatePattern('^[A-Za-z0-9_-]+$')][string]$ControlName = 'Revive-Control', [switch]$SkipPower)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

foreach ($tool in 'claude', 'node') { if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "'$tool' not found on PATH. Install it first (see README)." } }
$cfgFile = Join-Path $root 'config\sessions.json'
if (-not (Test-Path $cfgFile)) {
  $cfg = [ordered]@{ control = [ordered]@{ name = $ControlName; path = $root }; sessions = [ordered]@{} }
  $cfg | ConvertTo-Json -Depth 4 | Set-Content $cfgFile -Encoding utf8
  Write-Host "Created $cfgFile"
}
$cfg = Get-Content $cfgFile -Raw | ConvertFrom-Json
node (Join-Path $PSScriptRoot 'trust.js') $cfg.control.path | Out-Null
if ($cfg.sessions) { foreach ($p in $cfg.sessions.PSObject.Properties) { if (Test-Path $p.Value) { node (Join-Path $PSScriptRoot 'trust.js') $p.Value | Out-Null } } }

$me = "$env:COMPUTERNAME\$env:USERNAME"
$action  = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-WindowStyle Hidden -NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $PSScriptRoot 'boot-recover.ps1') + '"')
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $me; $trigger.Delay = 'PT30S'
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero)
$principal = New-ScheduledTaskPrincipal -UserId $me -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName 'ClaudeReviveBoot' -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Force | Out-Null
Write-Host "Registered logon task ClaudeReviveBoot"

if (-not $SkipPower) {
  powercfg /change standby-timeout-ac 0; powercfg /change hibernate-timeout-ac 0; powercfg /change monitor-timeout-ac 0
  Write-Host "Power: never sleep / hibernate / turn off screen while plugged in"
}
Write-Host "`nDone. Remaining manual steps: (1) BIOS 'Restore on AC Power Loss' = Power On  (2) auto-login  (3) the unplug test. See README.md."
