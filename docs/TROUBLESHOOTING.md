# Troubleshooting and lessons learned

Every item below cost real time while building this. Read it before you debug.

## 0. The recovery chain (anything missing breaks it)
`power returns â†’ BIOS powers on â†’ Windows signs in automatically â†’ logon task â†’ control session + Remote Control â†’ router/internet up`

Run `scripts\status.ps1` to see which link is missing.

## 1. PC stays off after a power cut
BIOS "Restore on AC Power Loss" is not **Power On** ([BIOS.md](BIOS.md)). Pick Power On, not Last State.

## 2. PC boots but sits at the sign-in screen
Nothing starts until someone signs in (the task runs *at logon*).
- **A PIN cannot be used for auto-login.** Use Sysinternals **Autologon** with the *account password*.
- **Microsoft account?** If Autologon does not work, first turn **off** Settings â†’ Accounts â†’ Sign-in options â†’ *"For improved security, only allow Windows Hello sign-in for Microsoft accounts on this device"*. Forgot the password? Reset it at account.live.com (do it yourself; keep passwords out of chats).
- "Remove the PIN" alone does not help: Windows then asks for the password instead.
- Windows 11 may show "PIN unavailable" after you toggled things; Autologon bypasses it.

## 3. A window says "Is this a project you trust?" and nobody can click it
Claude Code stores trust per folder in `~/.claude.json`, keyed by the path **as the OS reports it, including drive-letter case**. A session started as `f:\proj` and one started as `F:\proj` are different keys. Symptom: a folder you "always trusted" asks again.
- `scripts\trust.js` writes trust under both casings. `open-session.ps1` runs it automatically.
- Why Node: that file can contain both `c:/x` and `C:/x`; Windows PowerShell 5.1 `ConvertFrom-Json` throws *"duplicated keys"* on it. `JSON.parse` does not.
- Detection: a PowerShell window whose title is exactly `claude` (a healthy one shows the session name or "âœ³ Claude Code") is stuck on a prompt. `status.ps1` flags it.
- The "No, exit" option is highlighted by default. If you answer by hand, move to "Yes" first.

## 4. Two sessions fight, one shows "Remote Control disconnected â€¦ another connection took over (code 4090)"
Two `claude` processes were attached to the same session (e.g. you reopened a session that was already open, or `--continue` picked the same conversation).
- Always open through `open-session.ps1`; it refuses a duplicate Remote Control name.
- `--continue` resumes the *most recent* conversation in that folder; `--resume <sessionId>` is exact. Use `-SessionId` when you know it.

## 5. Wrong folder / typo in the path
Start-Process does not fail when `Set-Location` fails, so Claude opens in the wrong place. `open-session.ps1` checks the folder exists and exits with an error instead.

## 6. Remote Control flag quirks
- `claude --continue --remote-control "Name"` starts an interactive session with Remote Control (also available as `/remote-control` inside a session).
- `--remote-control` takes an *optional* name: put the name directly after it, and the prompt (if any) after that.
- Session names are limited to letters, digits, `-`, `_` here so the duplicate check can match the process command line.

## 7. The session did not appear on the phone yet
It needs ~30â€“60 s after sign-in (the task waits 30 s). Pull to refresh. If still missing: look at the PC window; check `state\boot.log`.

## 8. Unattended Windows behaviour that breaks it
- **Sleep/hibernate:** The setup commands set "never" while plugged in (SETUP-COMMANDS step 4). A sleeping PC drops Remote Control.
- **Windows Update restarts:** they are *clean* restarts (event 1074): the control session returns, but projects are not reopened (by design). Consider active hours / pause updates while away.
- **Terminal closes = session dies.** The session lives in a PowerShell window; closing it ends the session.

## 9. Why there is no "keep everything alive" watchdog
We tried a 5-minute watchdog that reopened sessions. It reopened sessions you closed on purpose, and after a crash it blindly restarted things that needed a human decision. The design here reopens *only* after a power cut, *only* interrupted sessions, decided by the control session.

## 10. Jobs and power cuts
Anything running dies with the power. Do not rely on Claude to "continue" a job that was not designed to resume. Checkpoint, make runs idempotent ("skip if the result file exists"), and keep results synced to a second disk. Resumed sessions are told to verify files before continuing and to stop if unsure.

## 11. Internet
The PC and the router/ONU lose power together. Even if the PC boots in 2 minutes, you cannot reach it until the router is up. A DC mini-UPS for the router fixes most outages. Mobile hotspot as fallback needs a phone/SIM at home.

## 12. Cause detection details
`boot-recover.ps1` reads the **System** log:
- `1074` (User32): shutdown/restart was *initiated* â†’ clean
- `6008` / Kernel-Power `41`: previous shutdown was unexpected â†’ power cut / reset / freeze
- Kernel-Power `41` with `BugcheckCode â‰  0`, or `1001` â†’ crash (blue screen)

The last-alive time comes from `6008` when present. The window of "active sessions" is the 6 hours before it.

## 13. Security reminders
Auto-login + Remote Control = full control for whoever has physical access or your Claude account. See README â†’ Security.

## 14. Undo everything
`scripts\uninstall.ps1`, Autologon â†’ Disable, revert the BIOS option, restore sleep settings, delete `config\` and `state\`. A backup of `~/.claude.json` is saved as `.bak-revive` each time trust is written.
