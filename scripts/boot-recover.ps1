<#
.SYNOPSIS  Runs at logon. Decides WHY the PC restarted, then starts the control session with instructions.
.DESCRIPTION
  1. Reads the Windows System event log:
       Event 1074            -> clean shutdown / restart (you, or Windows Update)
       Event 41 or 6008      -> unexpected shutdown (power cut / hard reset / freeze)
       Event 1001 or a non-zero BugcheckCode in Event 41 -> crash (blue screen)
  2. Lists Claude sessions whose transcript changed in the 6 h before the PC went down,
     and marks each 'mid-work' or 'idle' from the last record of its transcript.
  3. Writes state\last-boot-report.json and starts ONLY the control session with a prompt that says
     what to do (reopen interrupted sessions after a power cut; otherwise just report).
  4. Retries the control session up to 3 times if it does not come up healthy. No periodic scheduler.
.PARAMETER DryRun  Only print the report; start nothing.
#>
param([switch]$DryRun)
$root  = Split-Path $PSScriptRoot -Parent
$state = Join-Path $root 'state'; New-Item -ItemType Directory -Force $state | Out-Null
$log   = Join-Path $state 'boot.log'
function Log($m) { "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m" | Add-Content $log }
$cfg = Get-Content (Join-Path $root 'config\sessions.json') -Raw | ConvertFrom-Json
$ctlName = $cfg.control.name; $ctlPath = $cfg.control.path

# ---- 1. why did the PC restart? -------------------------------------------------------------
$boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
$ev = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41, 1074, 6008, 1001; StartTime = $boot.AddMinutes(-20) } -ErrorAction SilentlyContinue
$unexpected = @($ev | Where-Object { $_.Id -in 41, 6008 })
$clean      = @($ev | Where-Object { $_.Id -eq 1074 -and $_.TimeCreated -lt $boot.AddMinutes(2) })
$bug = $false
foreach ($e in ($ev | Where-Object { $_.Id -in 41, 1001 })) {
  if ($e.Id -eq 1001) { $bug = $true; continue }
  $x = [xml]$e.ToXml(); $b = ($x.Event.EventData.Data | Where-Object { $_.Name -eq 'BugcheckCode' }).'#text'
  if ($b -and $b -ne '0') { $bug = $true }
}
$cause = if ($unexpected.Count -and $bug) { 'CRASH' }
         elseif ($unexpected.Count)       { 'POWER_LOSS_OR_HARD_RESET' }
         elseif ($clean.Count)            { 'CLEAN_SHUTDOWN_OR_RESTART' }
         else                             { 'UNKNOWN' }

# when was the PC last alive?
$tOff = $boot
$e6008 = $ev | Where-Object { $_.Id -eq 6008 } | Select-Object -First 1
if ($e6008) { try { $tOff = [datetime]::Parse((($e6008.Properties[0].Value + ' ' + $e6008.Properties[1].Value) -replace '[^\x20-\x7E]', '')) } catch {} }
elseif ($clean.Count) { $tOff = ($clean | Select-Object -First 1).TimeCreated }

# ---- 2. which sessions were active? ---------------------------------------------------------
$cands = @()
Get-ChildItem (Join-Path $env:USERPROFILE '.claude\projects') -Directory -ErrorAction SilentlyContinue | ForEach-Object {
  Get-ChildItem $_.FullName -Filter *.jsonl -File | Where-Object { $_.LastWriteTime -ge $tOff.AddHours(-6) -and $_.LastWriteTime -le $tOff.AddMinutes(2) }
} | ForEach-Object {
  $f = $_; $cwd = $null; $last = $null
  foreach ($l in (Get-Content $f.FullName -Tail 80)) {
    try { $j = $l | ConvertFrom-Json } catch { continue }
    if ($j.cwd) { $cwd = $j.cwd }
    if ($j.type -in 'user', 'assistant') { $last = $j }
  }
  $st = 'idle'
  if ($last) {
    if ($last.type -eq 'user') { $st = 'mid-work' }                                   # a prompt/tool result nobody answered yet
    elseif ($last.message.content | Where-Object { $_.type -eq 'tool_use' }) { $st = 'mid-work' }   # a tool call was in flight
  }
  $name = $null
  if ($cfg.sessions) { foreach ($p in $cfg.sessions.PSObject.Properties) { if ($cwd -and ($p.Value -ieq $cwd)) { $name = $p.Name } } }
  if (-not $name -and $cwd) { $name = (Split-Path $cwd -Leaf) -replace '[^A-Za-z0-9_-]', '-' }
  $cands += [pscustomobject]@{ sessionId = $f.BaseName; name = $name; cwd = $cwd; lastActivity = $f.LastWriteTime.ToString('s')
                               minutesBeforeCut = [int]($tOff - $f.LastWriteTime).TotalMinutes; state = $st }
}
$cands = @($cands | Where-Object { $_.cwd -and ($_.cwd.TrimEnd('\') -ine $ctlPath.TrimEnd('\')) } | Sort-Object lastActivity -Descending)

$report = [pscustomobject]@{ bootTime = $boot.ToString('s'); cause = $cause; lastAlive = $tOff.ToString('s'); candidates = $cands
  note = 'cause inferred from the Windows event log: 1074 clean, 41/6008 unexpected, bugcheck = crash' }
$report | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $state 'last-boot-report.json') -Encoding utf8
Log "boot=$($boot.ToString('s')) cause=$cause candidates=$($cands.Count)"
if ($DryRun) { $report | ConvertTo-Json -Depth 4; exit }

# ---- 3. instructions for the control session --------------------------------------------------
$open = Join-Path $PSScriptRoot 'open-session.ps1'
$resumeFile = Join-Path $state 'resume-prompt.txt'
@"
The PC lost power or was hard-reset at about $($tOff.ToString('HH:mm')) and has just restarted. This session was cut off mid-work. Check carefully what was in progress: verify that files, outputs and running jobs are intact, do not redo work that already finished, then continue from where you left off. If anything looks corrupt or uncertain, stop and tell the user instead of guessing.
"@ | Set-Content $resumeFile -Encoding utf8
$prompt = @"
BOOT RECOVERY (automatic, $(Get-Date -Format 'yyyy-MM-dd HH:mm')). The PC just started. Read $state\last-boot-report.json (cause + sessions that were active before the PC went down). Follow this policy exactly:
1. cause = POWER_LOSS_OR_HARD_RESET: first tell the user in chat what you found. Then for each candidate with state 'mid-work' (or activity within ~30 minutes of the cut), reopen it ONLY via: powershell -File "$open" -Name <name> -Path <cwd> -SessionId <sessionId> -PromptFile "$resumeFile"  Check nothing is already running first; never start duplicates. Do not reopen 'idle' candidates; list them and let the user decide.
2. cause = CRASH, UNKNOWN or CLEAN_SHUTDOWN_OR_RESTART: do NOT open any project. Tell the user in chat the cause and which sessions were probably active, then wait for instructions.
3. Never start training runs or other long jobs yourself; resumed sessions decide for themselves, carefully. Afterwards wait for the user's instructions.
"@
$promptFile = Join-Path $state 'boot-prompt.txt'; Set-Content $promptFile $prompt -Encoding utf8

# ---- 4. start the control session (max 3 tries) -------------------------------------------------
for ($i = 1; $i -le 3; $i++) {
  Log "attempt $i starting $ctlName"
  Log (& $open -Name $ctlName -PromptFile $promptFile)
  Start-Sleep 150
  $c = Get-CimInstance Win32_Process -Filter "Name='claude.exe'" | Where-Object { $_.CommandLine -match ('--remote-control ' + [regex]::Escape($ctlName) + '(\s|$)') } | Select-Object -First 1
  $h = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match ("--remote-control '" + [regex]::Escape($ctlName) + "'") } | Select-Object -First 1
  $title = if ($h) { (Get-Process -Id $h.ProcessId -ErrorAction SilentlyContinue).MainWindowTitle } else { '' }
  if ($c -and $title -cne 'claude') { Log "$ctlName is up"; break }          # a window titled exactly "claude" = stuck on a prompt
  Log "not healthy (claude=$([bool]$c) title='$title') - restarting"
  if ($c) { Stop-Process -Id $c.ProcessId -Force -ErrorAction SilentlyContinue }
  if ($h) { Stop-Process -Id $h.ProcessId -Force -ErrorAction SilentlyContinue }
  Start-Sleep 3
}
