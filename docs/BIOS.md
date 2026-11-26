# BIOS: make the PC power on by itself after a power cut

Windows cannot do this. The firmware setting is called **"Restore on AC Power Loss"** (or similar). Set it to **Power On**.
Do **not** choose "Last State": if the PC was off when the power died it would stay off.

## Find your board
```powershell
Get-CimInstance Win32_BaseBoard | Select-Object Manufacturer, Product
```

## Generic steps
1. Restart and tap the BIOS key as soon as the screen goes black (**Del** or **F2** on most desktops; **F10**/**Esc**/**F12** on some brands).
2. Switch to the advanced view if there is an "Easy/EZ mode" (often **F7**).
3. Look under *Power*, *Power Management*, *APM* or *ACPI* for the option (names below).
4. Save and exit (**F10**).
5. If the BIOS has a search (often **Ctrl+F**), search "AC Power".

## Names by vendor
| Vendor | Typical path | Option name → value |
|---|---|---|
| MSI | Settings → Advanced → Power Management Setup | *Restore after AC Power Loss* → **Power On** |
| ASUS | Advanced → APM Configuration | *Restore AC Power Loss* → **Power On** |
| Gigabyte | Settings → Platform Power (or Power) | *AC BACK* → **Always On** |
| ASRock | Advanced → Chipset / ACPI Configuration | *Restore on AC/Power Loss* → **Power On** |
| Dell | Power Management | *AC Recovery* → **On** |
| HP | Advanced → Boot Options / Power | *After Power Loss* → **Power On** |
| Lenovo | Power | *After Power Loss* → **Power On** |

Only the MSI row has been verified by the author; the others are from vendor documentation and may differ by BIOS version. PRs welcome.

## Related options
- **ErP Ready / ErP Lot 3** (if present): set to **Disabled**; it can cut standby power and defeat the setting above.
- **Wake on LAN / PCIe wake**: optional extras, not needed for this project.
- **Fast Startup** (Windows): harmless here, but if the event-log cause looks wrong after a restart, try turning it off (Control Panel → Power Options → Choose what the power buttons do).

## Test it
Shut down, unplug the power cable for 10 seconds, plug it back in. The PC should start on its own without touching the power button.
