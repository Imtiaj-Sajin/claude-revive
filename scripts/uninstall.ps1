<#
.SYNOPSIS  Remove the logon task. Leaves your config, state and Claude sessions untouched.
#>
Unregister-ScheduledTask -TaskName 'ClaudeReviveBoot' -Confirm:$false -ErrorAction SilentlyContinue
Write-Host "Removed task ClaudeReviveBoot."
Write-Host "Not changed (do these yourself if you want them undone):"
Write-Host " - auto-login: run Sysinternals Autologon and click 'Disable'"
Write-Host " - BIOS 'Restore on AC Power Loss' setting"
Write-Host " - power/sleep settings (Settings > System > Power)"
Write-Host " - folder trust entries in ~/.claude.json (a backup .bak-revive is next to it)"
