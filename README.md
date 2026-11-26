# claude-revive

**Bring your Claude Code sessions back by themselves after a power cut, reboot or crash, and keep controlling your PC from your phone with Remote Control.**

If you run long jobs on a home or office Windows PC and travel, or live where power outages ("load shedding") are common, a power cut normally ends your remote access until someone is physically at the PC. `claude-revive` makes the PC recover on its own:

> power returns â†’ PC powers on â†’ signs in â†’ one **control** Claude Code session starts with Remote Control â†’ it works out *why* the PC went down and which sessions were running â†’ it reopens only the interrupted ones (after a power cut) or just tells you what happened (after a crash / normal restart). From then on you can open any project from your phone.

Keywords: Claude Code, Remote Control, power outage, load shedding, auto restart, auto login, Windows 11, Task Scheduler, restore on AC power loss, unattended PC, mobile.

---

## Quick start (3 steps)

1. **Clone**
   ```powershell
   git clone https://github.com/<your-user>/claude-revive.git
   cd claude-revive
   ```
2. **BIOS** (once, at the PC): set **Restore on AC Power Loss â†’ Power On**. Without it the PC stays off after a power cut and nothing else matters. Vendor names and exact menus: [docs/BIOS.md](docs/BIOS.md).
3. **Run Claude Code in this folder and let it do the rest**
   ```powershell
   claude
   ```
   Then type: **`set this up`**. Claude reads [CLAUDE.md](CLAUDE.md), explains the risk of auto-login and asks for your OK, runs the setup commands from [docs/SETUP-COMMANDS.md](docs/SETUP-COMMANDS.md) one at a time (startup task, optional sleep settings), downloads Microsoft's Autologon, checks its signature and opens it for you to enter your password, and finishes with a test checklist. Nothing is installed: no .exe, no service, just a scheduled task you can see in Task Scheduler.

**The test that matters:** shut the PC down, unplug it for 10 seconds, plug it back in, wait 3 minutes, then open the Claude app on your phone. Your control session should be online.

## Does it work without Claude?
No. The thing that comes back after a power cut *is* a Claude Code session; the scripts only start it and tell it what happened. You need Claude Code on the PC.

## Requirements
- Windows 10/11, PowerShell 5.1+ (built in)
- [Claude Code](https://claude.com/claude-code) signed in, with Remote Control available (`/remote-control` works in your sessions)
- Node.js (used by one small helper; it is also what the npm install of Claude Code runs on)
- The PC and your router on the same power (see [UPS note](#power-and-internet))
- A wired or reliable network connection that comes up without you

## What gets installed
| Piece | What it does |
|---|---|
| `ClaudeReviveBoot` scheduled task | At logon (+30 s) runs `scripts/boot-recover.ps1` |
| `scripts/boot-recover.ps1` | Classifies the restart from the Windows event log, builds a report, starts the control session (3 tries) |
| `scripts/open-session.ps1` | Opens any session with Remote Control: no duplicates, no trust prompt |
| `scripts/trust.js` | Pre-accepts Claude Code's "trust this folder" prompt for a path |
| `scripts/status.ps1` | Health check |
| [`docs/SETUP-COMMANDS.md`](docs/SETUP-COMMANDS.md) | The exact setup commands Claude runs for you (there is **no installer**) |
| `config/sessions.json` (yours, git-ignored) | Control session name/folder and your named projects |

## How the boot decision works
```
sign-in â”€â–º boot-recover.ps1 â”€â–º read System event log
                                  â”‚ 41 / 6008 â”€ unexpected shutdown â”€â–º POWER_LOSS_OR_HARD_RESET
                                  â”‚ + bugcheck (1001 / code â‰  0)    â”€â–º CRASH
                                  â”‚ 1074 â”€ clean shutdown/restart   â”€â–º CLEAN_SHUTDOWN_OR_RESTART
                                  â”” none                            â”€â–º UNKNOWN
        â””â–º list sessions active in the 6 h before the cut ('mid-work' vs 'idle')
        â””â–º start control session with a prompt:
              POWER_LOSS  â†’ tell you, reopen only mid-work sessions with a "verify, then continue carefully" prompt
              otherwise   â†’ open nothing, report in chat, wait for you
```
Sessions are never reopened just because a timer fired. If you close a window yourself it stays closed.

## Use it from your phone
Open the Claude app (or claude.ai/code) â†’ your control session. Examples:
- "open projectA" â†’ runs `open-session.ps1 -Name projectA`
- "open `D:\work\x` with remote control" â†’ any folder, trusted automatically
- "status" â†’ runs `scripts/status.ps1`

Add projects you restore often to `config/sessions.json` (copy [`config/sessions.example.json`](config/sessions.example.json)).

## Security: read this before enabling auto-login
- **Auto-login removes the sign-in screen.** Anyone who can physically power on the PC gets your desktop. Keep it in a locked room, use a strong account password, turn on BitLocker / Device Encryption if you can.
- **Remote Control can run commands on the PC.** Protect your Claude account (strong password, 2-step verification). Anyone with the account can control the PC.
- Autologon stores the password in Windows' encrypted LSA secrets. This repo never sees, asks for or stores your password; **you** type it into Microsoft's tool.
- You can undo it any time: [`scripts/uninstall.ps1`](scripts/uninstall.ps1) + Autologon â†’ Disable.

## Power and internet
- **A router/ONU on the same outage as the PC means no remote access even if the PC boots.** A small DC mini-UPS for the router is the best-value fix; a normal UPS for the PC gives clean shutdowns on short cuts.
- A PC on Ethernet through the router is fine: when power returns both start.
- Jobs that were running die with the power. Make them resumable (checkpoints, "skip finished" logic) and commit/push often.

## Limits (honest list)
- The BIOS step cannot be automated.
- "Which sessions were active" is inferred from Claude's transcript files (last 6 h before the cut); a session idle for longer is not listed.
- A power cut, a hard reset and a hung PC look identical in the event log; all are treated as `POWER_LOSS_OR_HARD_RESET`.
- If the router or Claude's servers are down, you cannot reach the PC until they return.
- The crash branch (`1001` / non-zero bugcheck code) comes from Windows documentation, not from a real blue-screen test: please verify on your machine.

## Troubleshooting
Everything we hit while building this (trust prompts, duplicate sessions, drive-letter casing, auto-login on Microsoft accounts, why PIN does not work, router power, â€¦) is in **[docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)**.

## Contributing
Issues and PRs welcome, especially: BIOS menu names for more boards, Windows 10 results, Linux/macOS ports. Please keep personal paths and names out of examples.

## License
[MIT](LICENSE)
