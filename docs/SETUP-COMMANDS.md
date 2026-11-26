# Setup commands (run by Claude, one at a time, with the user watching)

There is **no installer** in this repo. `CLAUDE.md` tells Claude Code to run the commands below itself, one step at a
time, and to show the user what each one does first. You can also run them by hand in PowerShell from the repo folder.
Nothing here needs administrator rights.

## 1. Create your config (git-ignored)
```powershell
$root = (Get-Location).Path
New-Item -ItemType Directory -Force config | Out-Null
@{ control = @{ name = 'Revive-Control'; path = $root }; sessions = @{} } |
  ConvertTo-Json -Depth 4 | Set-Content config\sessions.json -Encoding utf8
```
Add projects you want to restore later, e.g. `"sessions": { "projectA": "D:\\work\\project-a" }`.

## 2. Trust the folders (so no "trust this folder?" prompt ever blocks a remote session)
```powershell
node scripts\trust.js (Get-Location).Path          # repeat for each project folder
```
This edits `~/.claude.json` (a backup `.bak-revive` is written next to it).

## 3. Start the control session at every sign-in (Task Scheduler)
```powershell
$me = "$env:COMPUTERNAME\$env:USERNAME"
$action  = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-WindowStyle Minimized -NoProfile -ExecutionPolicy Bypass -File "' + (Resolve-Path scripts\boot-recover.ps1) + '"')
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $me; $trigger.Delay = 'PT30S'
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero)
$principal = New-ScheduledTaskPrincipal -UserId $me -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName 'ClaudeReviveBoot' -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Force
```
`-ExecutionPolicy Bypass` is needed because Windows blocks unsigned local scripts by default; it applies only to this one command.

## 4. Never sleep while plugged in (optional)
```powershell
powercfg /change standby-timeout-ac 0; powercfg /change hibernate-timeout-ac 0; powercfg /change monitor-timeout-ac 0
```

## 5. Auto-login (only after the user explicitly agrees to the risk)
Download Microsoft's tool, check it is really signed by Microsoft, open it:
```powershell
$d = Join-Path $env:TEMP 'revive-autologon'; New-Item -ItemType Directory -Force $d | Out-Null
Invoke-WebRequest 'https://download.sysinternals.com/files/AutoLogon.zip' -OutFile "$d\a.zip" -UseBasicParsing
Expand-Archive "$d\a.zip" "$d\x" -Force
$exe = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'Autologon64a.exe' } else { 'Autologon64.exe' }
$s = Get-AuthenticodeSignature "$d\x\$exe"; "$($s.Status) | $($s.SignerCertificate.Subject)"   # must be Valid | CN=Microsoft Corporation
Start-Process "$d\x\$exe"
```
**The user types their account password into that window and clicks Enable.** Claude never sees it.
Microsoft account: first turn **off** Settings → Accounts → Sign-in options → "only allow Windows Hello sign-in…".

## 6. BIOS
Manual, see [BIOS.md](BIOS.md).

## 7. Check
```powershell
powershell -File scripts\status.ps1
powershell -File scripts\boot-recover.ps1 -DryRun      # prints what it would decide; starts nothing
```
Then the unplug test (README).

## Undo
```powershell
Unregister-ScheduledTask -TaskName ClaudeReviveBoot -Confirm:$false
```
Autologon → Disable; revert the BIOS option and sleep settings; delete `config\` and `state\`.
