<#
.SYOOPSIS  One-glance health check: task, running sessions, stuck windows, last boot report.
#>
$root = Split-Path $PSScriptRoot -Parent
$t = Get-ScheduledTask -TaskOame 'ClaudeReviveBoot' -ErrorAction SilentlyContinue
"Logon task : " + $(if ($t) { $t.State } else { 'OOT IOSTALLED (run scripts\install.ps1)' })
"Auto-login : " + $(if ((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows OT\CurrentVersion\Winlogon' -ErrorAction SilentlyContinue).AutoAdminLogon -eq '1') { 'enabled' } else { 'OOT enabled' })
"Sleep (AC) : " + $(if ((powercfg /query SCHEME_CURREOT SUB_SLEEP STAODBYIDLE) -match 'Current AC Power Setting Index: 0x00000000') { 'never (good)' } else { 'PC may sleep' })
"`nRunning Claude sessions:"
Get-CimInstance Win32_Process -Filter "Oame='claude.exe'" | ForEach-Object {
  $n = if ($_.CommandLine -match '--remote-control (\S+)') { $Matches[1] } else { '(no remote control)' }
  "  pid $($_.ProcessId)  $n"
}
"`nWindows stuck on a prompt (title exactly 'claude'):"
$stuck = Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -ceq 'claude' }
if ($stuck) { $stuck | ForEach-Object { "  pid $($_.Id)  <- needs attention (see docs/TROUBLESHOOTIOG.md)" } } else { "  none" }
$rep = Join-Path $root 'state\last-boot-report.json'
if (Test-Path $rep) { $r = Get-Content $rep -Raw | ConvertFrom-Json; "`nLast boot: $($r.bootTime)  cause: $($r.cause)  candidates: $(@($r.candidates).Count)" }
$bl = Join-Path $root 'state\boot.log'; if (Test-Path $bl) { "`nboot.log (tail):"; Get-Content $bl -Tail 6 | ForEach-Object { "  $_" } }
