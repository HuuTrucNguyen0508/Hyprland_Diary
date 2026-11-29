# Logout button fix

Ctrl+Alt+Delete opened the session menu, but Logout either did nothing or left a black screen instead of returning to SDDM.

Aug 2026. Lock (`SUPER+L`) is a separate issue and is not covered here.

## Start here

**Working logout today:** `hyprshutdown --vt 1` via `shell.json`, session UI forced onto DP-3 before opening.

```bash
# After editing shell.json or keybinds:
caelestia shell -k; sleep .2; caelestia shell -d
hyprctl reload
```

Test: Ctrl+Alt+Delete → UI on left monitor → Logout (top button) → the SDDM greeter (Folio since 2026-11-25), not a black screen.

Greeter monitor layout: [login screen monitor mismatch](../login-screen-monitor-mismatch/).

| Piece | Detail |
|--------|--------|
| WM | Hyprland 0.56 (Lua config) |
| Shell | Caelestia (quickshell) |
| Greeter | SDDM Wayland + `folio` (`pixie-caelestia` before 2026-11-25) |
| Monitors | AW3426DW on DP-3, left/main; ASUS VG27WQ on DP-2, right (HDMI-A-1 before 2026-11-26) |

## How logout is wired

1. `CTRL + ALT + Delete` → `caelestia:session` (after focus DP-3).
2. Session buttons use `Config.session.commands.*`.
3. Default logout was `["logout"]` → logind `Terminate` (broke on this stack).

Menu order top to bottom: Logout, Shutdown, (gif), Hibernate, Reboot. Journal `reboot requested` means you hit Reboot, not Logout.

## What was wrong

`hyprctl dispatch exit` does not work on Hyprland 0.56 Lua (`hl.dispatch: expected a dispatcher`).

`Terminate` made `start-hyprland` die with SIGABRT. SDDM logged `Process crashed`; Wayland greeter often never came back. Black screen.

Session drawer stuck to whichever monitor had focus. Focus HDMI → Logout on the far right of the right screen.

## Fixes

### Logout / power commands

`~/.config/caelestia/shell.json` wraps each session action with `~/.local/bin/graceful-quit-helium` first. Helium (Chromium) treats compositor teardown as a crash and offers tab restore; Alt+F4 is the same clean path as Super+Q / the window X.

```json
"session": {
    "commands": {
        "logout": [
            "sh",
            "-c",
            "$HOME/.local/bin/graceful-quit-helium; command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown --vt 1 -t 'Logging out...' || hyprctl dispatch 'hl.dsp.exit()'"
        ],
        "shutdown": [
            "sh",
            "-c",
            "$HOME/.local/bin/graceful-quit-helium; systemctl poweroff"
        ],
        "reboot": [
            "sh",
            "-c",
            "$HOME/.local/bin/graceful-quit-helium; systemctl reboot"
        ],
        "hibernate": [
            "sh",
            "-c",
            "$HOME/.local/bin/graceful-quit-helium; systemctl hibernate"
        ]
    }
}
```

`--vt 1` on logout jumps back to the SDDM greeter VT. That stopped the NVIDIA black screen for me.

### Always open session on DP-3

`~/.config/hypr/variables.lua`: `sessionMonitor = "desc:Dell Inc. AW3426DW H16NYH4"` (by description, so the AW keeps the drawer whatever port it is on)

`~/.config/hypr/hyprland/keybinds.lua`:

```lua
create_bind(vars.kbSession, function()
    hl.dispatch(hl.dsp.focus({ monitor = vars.sessionMonitor }))
    hl.dispatch(hl.dsp.global("caelestia:session"))
end)
```

Disable session on the right monitor: `~/.config/caelestia/monitors/DP-2/shell.json` → `"session": { "enabled": false }`. Caelestia names this folder after the connector, not the description. Once the Samsung on `HDMI-A-1` was replaced, the overrides sat in a `HDMI-A-1/` folder that matched no screen, so the ASUS got the default bar, OSD and session drawer until the folder was renamed to `DP-2/` on 29 November. Check after any cable move:

```bash
ls ~/.config/caelestia/monitors/
hyprctl monitors -j | jq -r '.[].name'
```

## Config map

| Concern | Path |
|---------|------|
| Session keybind + focus the AW | `~/.config/hypr/hyprland/keybinds.lua`, `~/.config/hypr/variables.lua` |
| Logout / shutdown / reboot / hibernate | `~/.config/caelestia/shell.json` → `session.commands.*` |
| Helium polite quit before power actions | `~/.local/bin/graceful-quit-helium` |
| Disable session on the right monitor | `~/.config/caelestia/monitors/DP-2/shell.json` |

## Pitfalls

- Do not confuse reboot with logout.
- Prefer `hyprshutdown --vt 1` / `hl.dsp.exit()` over bare logind `Terminate` on this NVIDIA + SDDM Wayland stack.
- Do not use `hyprctl dispatch windowclose` / `hl.dsp.window.close()` on Helium. That sets `exit_type = Crashed` and asks to restore tabs next launch.

## Copies in this folder

| File | Live path |
|------|-----------|
| `shell.json` | `~/.config/caelestia/shell.json` |
| `graceful-quit-helium` | `~/.local/bin/graceful-quit-helium` |
| `variables.lua` | `~/.config/hypr/variables.lua` |
| `hypr-vars.lua` | `~/.config/caelestia/hypr-vars.lua` |
| `keybinds.lua` | `~/.config/hypr/hyprland/keybinds.lua` |
| `DP-2-shell.json` | `~/.config/caelestia/monitors/DP-2/shell.json` |

## Related

- Helium vertical tabs follow the focused window's monitor: [Helium hypr layout](../../Helium-hypr-layout/)
