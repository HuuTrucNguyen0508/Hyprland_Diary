# Wuthering Waves: Steam play and the Kuro launcher

## Start here

This records a CachyOS/Hyprland setup for Wuthering Waves and the separate Wine launcher. September 2026 work kept game launch settings simple and fixed a Kuro launcher window that Wine moved off the left edge of the main display.

The live configuration was checked on 8 October. Steam still selects `proton-cachyos-slr` for app `3513350` and has empty launch options. The previous Steam manifest and Proton prefix are absent from their recorded paths, so this entry does not claim the Steam game is currently installed or working there. Lutris still points at the Kuro client on `/mnt/games/Wuthering Waves` with the placement helper enabled.

## Keep the two launch paths separate

| Path | Recorded purpose | Configuration |
|---|---|---|
| Steam app `3513350` | Game play on the SATA SSD's native btrfs filesystem | Empty launch options; `proton-cachyos-slr` selected |
| Lutris `wuwa-client` | Open the Kuro launcher when needed | DW-Proton Latest; Gamescope and MangoHud disabled; nonblocking prelaunch helper |

The previous Steam path was `~/.local/share/Steam/steamapps/common/Wuthering Waves`, with prefix `~/.local/share/Steam/steamapps/compatdata/3513350/pfx`. Only the game directory remains at the first path during this check. The Lutris prefix is `~/Games/wuwa-prefix`. `/mnt/games` is `/dev/nvme0n1p3`, label `GAMES`, mounted as NTFS through `fuseblk`; it is not the btrfs Steam location.

Local troubleshooting established a preference for empty Steam launch options with ACE, the game's anti-cheat. Keep MangoHud and other injected overlays or launch wrappers out of this setup. The external helpers below use process statistics and scheduler priorities. Their existence does not establish compatibility with future anti-cheat updates or a measurable FPS gain.

## Launcher window placement

The live Hyprland rules match `steam_app_default` with title `Wuthering Waves`, or class `launcher_main.exe`. They float, center, and pin the window on `DP-3`. Wine can move the window again after mapping, so a one-time center rule was insufficient.

Lutris starts `~/.local/bin/wuwa-launcher-keep-on-screen` before launch without waiting for it to finish. For 120 seconds it polls clients every 0.2 seconds. It recenters matching windows if less than 60% of their area overlaps `DP-3`, or their left edge is within 40 pixels of that monitor's left edge. It focuses the monitor and matching window while correcting placement.

```bash
hyprctl -j clients | jq '.[] | select(.title == "Wuthering Waves" or (.class | contains("launcher_main"))) | {class, title, at, size, monitor}'
rg -n -A 20 'name = "wuwa-launcher"' ~/.config/caelestia/hypr-user.lua
pgrep -af wuwa-launcher-keep-on-screen
```

If the launcher is open and still drifting, run the helper manually. Its match includes any client titled `Wuthering Waves`, so use this with the launcher, away from a running game session.

```bash
WUWA_KEEP_SECONDS=30 ~/.local/bin/wuwa-launcher-keep-on-screen
```

Overrides are `WUWA_KEEP_MONITOR`, `WUWA_KEEP_SECONDS`, and `WUWA_KEEP_INTERVAL`. After live window-rule edits, `hyprctl reload` loads the rules. The documentation update did not launch a game or restart the compositor.

## Black launcher content

The local `~/webview2-workaround.sh` handles a separate Wine/WebView transparency problem. It finds the newest four-part version directory under `/mnt/games/Wuthering Waves`, checks for the `AllowsTransparency` byte pattern in `launcher_main.dll`, backs up the DLL if needed, and uses `bbe` to patch from the backup. Lutris also sets `WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS` to `--disable-gpu --disable-gpu-compositing`.

[webview2-workaround.sh](webview2-workaround.sh) is a historical snapshot for inspecting the exact patch. It is not invoked by the documented prelaunch command. No DLL was patched or copied during this update, and no current launcher freeze or black-content failure was reproduced. A launcher update can replace the DLL or change the expected pattern.

## External session observations

The installed helpers run in separate terminals after or before starting Steam:

```bash
~/.local/bin/wuwa-session-log comparison 1
~/.local/bin/wuwa-boost -10 2
```

The logger waits for the game process and writes CSV plus a summary under `~/.local/state/wuwa/sessions/`. It samples NVIDIA statistics, system CPU counters, process `%cpu` and RSS, and disk counters. It does not measure FPS. Process `%cpu` comes from `ps`, which averages over process lifetime.

The current summary has incorrect column indexes and includes trailing metadata in its sample count. Do not use its averages for performance claims. In the raw CSV, `gpu_util` is column 2, `cpu_total` is column 8, `cpu_iowait` is column 9, and `wuwa_cpu_pct` is column 10. The disk reader also expects device names at the start of `/proc/diskstats` lines, which actually begin with numeric IDs, and selects incorrect fields. Treat its disk throughput as unreliable. These are limitations found while inspecting the snapshot; the live scripts were left unchanged.

The boost helper reapplies `renice` and best-effort `ionice` to the Steam app's processes every two seconds. This machine's script refuses nice values below `-11`; negative nice requires the existing permission configuration. It suppresses individual priority-setting errors, so inspect `ps -o pid,ni,comm -p <PID>` to confirm the effect. Ctrl+C stops the watcher; applied priorities remain until the processes exit.

Earlier observations about ray tracing, frame generation, arbitrary FPS caps, or Lahai-Roi performance were not remeasured here. No numeric performance conclusion is added from config files alone.

## Live paths and copies

Prefer live paths if snapshots drift.

| Piece | Live path | Copy |
|---|---|---|
| Lutris configuration | `~/.local/share/lutris/games/wuwa-client-*.yml` | [lutris-settings-excerpt.yml](lutris-settings-excerpt.yml), home path sanitized |
| Placement helper | `~/.local/bin/wuwa-launcher-keep-on-screen` | [wuwa-launcher-keep-on-screen](wuwa-launcher-keep-on-screen) |
| Hyprland rules | `~/.config/caelestia/hypr-user.lua` | [hypr-user-rules.lua](hypr-user-rules.lua), excerpt |
| WebView patch | `~/webview2-workaround.sh` | [webview2-workaround.sh](webview2-workaround.sh) |
| Session logger | `~/.local/bin/wuwa-session-log` | [wuwa-session-log](wuwa-session-log) |
| Priority helper | `~/.local/bin/wuwa-boost` | [wuwa-boost](wuwa-boost) |

The helper and patch script copies are verbatim. No game binaries, prefixes, private session logs, or Steam account configuration are included.

## Related

- [TURZX USB stability](../TURZX-SCREEN/usb-stability/) covers slower panel uploads under GPU load.
- [Authentication dialogs](../Loging%20screen%20and%20logout%20button/authentication-on-right-monitor/) covers desktop prompts for authorized privileged operations.
