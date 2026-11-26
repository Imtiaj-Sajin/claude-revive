# claude-revive: instructions for Claude Code

You are running inside the **claude-revive** repo. Your job is to help the user set up (or operate) a Windows PC
that brings a *control* Claude Code session back by itself after a power cut or restart, so the user can keep
driving the PC from the Claude mobile app / claude.ai/code via Remote Control.

Read `README.md` first for the big picture and `docs/TROUBLESHOOTING.md` for every known pitfall.

## Hard rules
- **Never shut down, restart, sleep or hibernate the PC** unless the user explicitly asks in that message.
- **Never ask for, read, type or store the user's password or PIN.** The user types it into Autologon themselves.
- **Never start duplicate sessions.** Always open sessions through `scripts\open-session.ps1` (it blocks duplicates and pre-trusts the folder). Never run a bare `claude --continue` for a project that may already be open.
- **Do not add periodic "watchdog" tasks that reopen sessions.** A closed window must stay closed.
- Do not commit `config\sessions.json` or `state\` (they are git-ignored and contain the user's paths).

## Setup flow (when the user says "set this up")
Go step by step and confirm each risky step. Do not batch them silently.

1. **Check prerequisites.** Windows 10/11, PowerShell 5.1+, `claude` and `node` on PATH, signed in to Claude Code, Remote Control available on the account. Tell the user what is missing; do not guess.
2. **Explain the security trade-off and get an explicit yes** before touching auto-login:
   - Auto-login means anyone who can physically power on the PC gets a signed-in desktop (no PIN/password at the lock screen).
   - The Remote Control session can run commands on the PC, so the user's Claude account must be kept secure.
   - Mitigations: PC in a locked room, strong account password, BitLocker/Device Encryption if available, 2-step verification on the account.
   If the user declines, stop; without auto-login the PC waits at the sign-in screen after a power cut and nothing works.
3. **Ask which sessions** the user may want to restore (project name + folder). Use neutral names (`projectA`...) only if the user wants; real names are fine in their *local* `config\sessions.json`.
4. Run the commands in `docs/SETUP-COMMANDS.md` steps 1-4 **one at a time**, telling the user what each does (config, folder trust, logon task, optional no-sleep). There is no installer script; skip step 4 (sleep) if the user does not want it.
5. **Auto-login:** if the user said yes, run step 5 of `docs/SETUP-COMMANDS.md` (download Microsoft's Autologon, verify the signature, open it). Tell the user to enter their account password there and click Enable. For a Microsoft account they may first need Settings > Accounts > Sign-in options > turn **off** "only allow Windows Hello sign-in for Microsoft accounts on this device". Use the account password, not the PIN.
6. **BIOS:** you cannot do this. Show `docs/BIOS.md` and ask the user to set "Restore on AC Power Loss" to **Power On**. Ask them which motherboard they have; you can look it up with `Get-CimInstance Win32_BaseBoard`.
7. **Verify:** run `scripts\status.ps1` and `scripts\boot-recover.ps1 -DryRun`. Then tell the user to do the **unplug test** (README, step 3): shut down, unplug 10 s, plug in, wait 3 minutes, check the phone.

## What the control session does after a boot
`scripts\boot-recover.ps1` starts you with a *BOOT RECOVERY* prompt. Follow it exactly:
- cause `POWER_LOSS_OR_HARD_RESET` -> tell the user, reopen only `mid-work` sessions via `open-session.ps1 ... -SessionId ... -PromptFile ...`, list `idle` ones for the user to decide.
- cause `CRASH`, `UNKNOWN`, `CLEAN_SHUTDOWN_OR_RESTART` -> open nothing; report in chat and wait.
- Never start training runs or long jobs yourself.

## Operating on request
- Open a configured project: `powershell -File scripts\open-session.ps1 -Name projectA`
- Open any folder: `... -Name tmp -Path "D:\some\folder"`
- Health: `scripts\status.ps1`. A PowerShell window titled exactly `claude` is stuck on a prompt: run `node scripts\trust.js "<folder>"`, close that window, reopen via `open-session.ps1`.
- Before launching anything, list running sessions: `Get-CimInstance Win32_Process -Filter "Name='claude.exe'"`.
