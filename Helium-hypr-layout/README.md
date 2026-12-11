# Helium layout follows Hyprland monitors

Sep 2026, updated Nov 2026. Vertical tabs on both screens: left strip on the Alienware AW3426DW (left, DP-3), right strip on the ASUS VG27WQ (right, DP-2). Config keys match monitors by `desc:` so a cable swap does not flip the sides; a bare connector name still works as a key. If the strip stays on the wrong side after a move, the helper probably died or Helium was launched without CDP.

## Start here

Helium stores layout in profile-wide prefs (`helium.browser.layout` and
`helium.browser.vertical_right_aligned`). This helper watches Hyprland window
moves and sets both over Chromium DevTools on localhost.


| Monitor (config key)                                         | Connector now    | Layout   | Tab side |
| ------------------------------------------------------------ | ---------------- | -------- | -------- |
| `desc:Dell Inc. AW3426DW H16NYH4` (left, 3440×1440)          | DP-3             | vertical | left     |
| `desc:ASUSTek COMPUTER INC VG27WQ S6LMDW006081` (right, 1440p) | DP-2           | vertical | right    |


```bash
cat ~/.config/helium-hypr-layout/config.json
systemctl --user status helium-hypr-layout
~/.local/bin/helium-hypr-layout --once --force
cat ~/.local/state/helium-hypr-layout/state.json
```

Launch Helium through `~/.local/bin/helium` so CDP is on (port 9333). The AppImageLauncher `.desktop` Exec lines were pointed at that wrapper. AppImageLauncher may rewrite them on an upgrade, so check if layout stops following monitors.

The daemon runs as the systemd user unit `helium-hypr-layout.service` (`Restart=always`). The unit stays disabled; the `execs.lua` line inside `hyprland.start` imports `HYPRLAND_INSTANCE_SIGNATURE` into systemd and restarts the unit on each Hyprland login. To restart it by hand:

```bash
systemctl --user restart helium-hypr-layout.service
```

Don't start the daemon with `--daemon &` from a terminal. On 2026-11-06 an instance started that way died with its shell and the strip stopped following moves, with no log anywhere. If systemd's copy of the signature is stale (Hyprland restarted inside the same user session), the script falls back to the newest live socket under `$XDG_RUNTIME_DIR/hypr/`.

Sanity check: move Helium between the two screens and watch:

```bash
journalctl --user -u helium-hypr-layout -f
# expect: AW (DP-3) -> vertical/left / ASUS (DP-2) -> vertical/right
```

`Default/Preferences` on disk lags: Chromium flushes it lazily, so check the journal line, not the file.

## How it works

1. `~/.local/bin/helium` launches the AppImage with `--remote-debugging-port=9333` (localhost only).
2. `helium-hypr-layout --daemon` listens on Hyprland `socket2` (`movewindowv2`, `openwindow`, focus changes, …) and also polls about once a second.
3. It picks the most recently focused Helium window, maps its monitor name through the config, and sets layout + tab side over CDP.
   It opens `chrome://settings/appearance` as a background tab for ~50 ms (the only page allowed to set Helium prefs). Until 2026-12-01 it opened it in the foreground, which hid the page you were on for a moment at every monitor change. `hidden: true` targets would avoid the tab entirely but still crash Helium 0.22.
4. If Helium is not listening on CDP, it writes `~/.config/net.imput.helium/Default/Preferences` so the next cold start matches.

One Helium profile means one layout at a time. Two windows on different monitors will fight; the focused window wins.

## Live paths


| Piece          | Path                                                                               |
| -------------- | ---------------------------------------------------------------------------------- |
| Launcher       | `~/.local/bin/helium`                                                              |
| Daemon         | `~/.local/bin/helium-hypr-layout`                                                  |
| Config         | `~/.config/helium-hypr-layout/config.json`                                         |
| State          | `~/.local/state/helium-hypr-layout/state.json`                                     |
| Log            | `journalctl --user -u helium-hypr-layout`                                          |
| Autostart      | `~/.config/hypr/hyprland/execs.lua` (`hyprland.start`)                             |
| Unit           | `~/.config/systemd/user/helium-hypr-layout.service` (started from `execs.lua`)     |
| Helium profile | `~/.config/net.imput.helium/Default/Preferences`                                   |
| Desktop Exec   | `~/.local/share/applications/appimagekit_*-Helium.desktop` → `~/.local/bin/helium` |


Prefer live paths if copies in this folder drift.

## Commands

```bash
# Force a layout + side now (Helium must be running via the wrapper)
~/.local/bin/helium-hypr-layout --set vertical --side left
~/.local/bin/helium-hypr-layout --set vertical --side right

# Apply for whatever monitor Helium is on
~/.local/bin/helium-hypr-layout --once --force

# Change the mapping
edit ~/.config/helium-hypr-layout/config.json
# layout: classic | compact | vertical | dynamic
# side: left | right
```

Port override: `HELIUM_REMOTE_DEBUG_PORT=9333`.

## Copies in this folder


| File                         | What it is                       |
| ---------------------------- | -------------------------------- |
| `helium`                     | AppImage launcher with CDP flags |
| `helium-hypr-layout`         | Event listener + CDP pref setter |
| `config.json`                | Monitor → layout + side map      |
| `helium-hypr-layout.service` | systemd user unit                |
| `execs-snippet.lua`          | Autostart line from `execs.lua`  |


## Related

- Polite Helium quit (Alt+F4 / session actions): [logout-button](../Loging%20screen%20and%20logout%20button/logout-button/)

