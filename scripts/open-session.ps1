<#
.SYNOPSIS  Open (or reopen) one Claude Code session with Remote Control, safely.
.EXAMPLE   open-session.ps1 -Name projectA                      # name from config\sessions.json
.EXAMPLE   open-session.ps1 -Name tmp -Path "D:\work\other"     # any folder
.EXAMPLE   open-session.ps1 -Name projectA -SessionId <id> -PromptFile state\resume-prompt.txt
Refuses to start a duplicate (two processes on one session fight over Remote Control).
Marks the folder as trusted first, so no "Do you trust this folder?" prompt appears.
#>
param(
  [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Name,
  [string]$Path, [string]$SessionId, [string]$PromptFile
)
$root = Split-Path $PSScriptRoot -Parent
$cfgFile = Join-Path $root 'config\sessions.json'
$cfg = if (Test-Path $cfgFile) { Get-Content $cfgFile -Raw | ConvertFrom-Json } else { $null }

if (-not $Path -and $cfg) {
  if ($Name -eq $cfg.control.name) { $Path = $cfg.control.path } else { $Path = $cfg.sessions.$Name }
}
if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { Write-Output "ERROR: no existing folder known for '$Name' (got: '$Path')"; exit 1 }

# duplicate guard: is a claude.exe already running with this Remote Control name?
$dup = Get-CimInstance Win32_Process -Filter "Name='claude.exe'" |
  Where-Object { $_.CommandLine -match ('--remote-control ' + [regex]::Escape($Name) + '(\s|$)') } | Select-Object -First 1
if ($dup) { Write-Output "ALREADY RUNNING: $Name (pid $($dup.ProcessId)) - not starting a duplicate"; exit 0 }

# trust the folder under both drive-letter casings (see docs/TROUBLESHOOTING.md)
$resolved = node (Join-Path $PSScriptRoot 'trust.js') $Path
if (-not $resolved) { Write-Output "ERROR: could not mark folder trusted (is Node.js installed?)"; exit 1 }

$resume = if ($SessionId) { "--resume $SessionId" } else { "--continue" }
$tail   = if ($PromptFile) { " (Get-Content -Raw -LiteralPath '" + ($PromptFile -replace "'", "''") + "')" } else { "" }
$cmd = "Set-Location -LiteralPath '" + ($resolved -replace "'", "''") + "'; claude $resume --remote-control '$Name'$tail"
Start-Process powershell.exe -ArgumentList '-NoExit', '-ExecutionPolicy', 'Bypass', '-Command', $cmd
Write-Output "STARTED: $Name in $resolved"
