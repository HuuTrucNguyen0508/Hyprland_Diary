# Wuthering Waves: Lutris play from the Windows install, and the Kuro launcher

## Start here

This is for anyone running Wuthering Waves on CachyOS/Hyprland from the same install a Windows dual boot uses, through Lutris. It covers where the game lives, the two fixes the Kuro launcher needs under Wine (black window, window drifting off screen), and what to leave alone while the game runs.

Since 26 November 2026 the game is no longer on Steam. The Steam copy was unstable on Linux, so the one install is the Windows 11 side's, on the shared NTFS partition, and Linux runs it through Lutris. Everything Steam-specific from September and October (app `3513350`, empty launch options, `wuwa-boost`) is retired; see [Retired: the Steam setup](#retired-the-steam-setup).

Checked against the live config on 30 November 2026, with the game not running.

## Where things are

| Piece | Where |
|---|---|
| Lutris game | `wuwa-client`, runner Wine, version DW-Proton Latest, prefix `~/Games/wuwa-prefix` |
| Kuro launcher | `/mnt/games/Wuthering Waves/launcher.exe` (versioned launcher folders such as `3.1.0.1/` next to it) |
| Game client | `/mnt/games/Wuthering Waves UHD/Wuthering Waves Game/Client/Binaries/Win64/Client-Win64-Shipping.exe` (about 137 GB) |
| Partition | `/mnt/games` is `nvme0n1p3`, label `GAMES`, Windows `E:`. The prefix maps `E:` to it (`dosdevices/e:` → `/mnt/games`) |
| Filesystem | `ntfs3` since 27 November 2026, falling back to `ntfs-3g` (`fuseblk`) at boot if Windows left the volume dirty. `games-ntfs3 status` says which one is active |

The game stays on NTFS because Windows plays the same files. Linux-only games go on the btrfs `/mnt/fast` instead.

Wine under ntfs3 cannot load compressed `.exe` or `.dll` files (`mmap(write) compressed not supported`). If a game update ever ships compressed files, decompress them from Windows (`compact /u`) or run `games-ntfs3 revert` to go back to ntfs-3g.

## Launching

Lutris runs [`wuwa-launcher-prelaunch`](wuwa-launcher-prelaunch) first and waits for it (`prelaunch_wait: true`). It does two things:

1. Runs [`webview2-workaround.sh`](webview2-workaround.sh) to fix the black launcher (below). This has to finish before the launcher starts, which is why Lutris waits.
2. Starts [`wuwa-launcher-keep-on-screen`](wuwa-launcher-keep-on-screen) in the background and returns, so the launcher can open while it watches.

Lutris also sets `WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS=--disable-gpu --disable-gpu-compositing` and has MangoHud on. Gamescope is off: under gamescope the launcher gets no Hyprland surface, so the rules below can't place it.

## Black launcher window

The launcher's WebView draws a transparent (black) window under Wine. The fix patches `launcher_main.dll` in the newest version folder, replacing the `AllowsTransparency` property record with a same-length `IsEnabled` one so the window is drawn opaque. Game binaries and anti-cheat files are never touched.

The script lives in the game folder (`~/webview2-workaround.sh` is a symlink to it). It is Python now; the September version was a `bbe` one-liner. It:

- takes a lock under `~/.local/state/wuwa/`, so two launches can't patch at once
- does nothing if the DLL is already patched, and refuses (leaving the file alone) if the layout doesn't look like the expected launcher
- keeps a backup named after the original's SHA-256, then swaps the patched file in atomically

A launcher update ships a new version folder with an unpatched DLL, so this runs on every launch.

## Launcher drifting off screen

Wine moves the launcher window after it maps, often past the left edge of the AW. A one-shot `center` rule loses that race.

Two pieces fix it. The Hyprland rules ([excerpt](hypr-user-rules.lua)) float, center and pin the launcher on the AW3426DW. They match by `desc:`, so a cable swap doesn't break them. The launcher shows up as class `steam_app_default` with title `Wuthering Waves`, or as class `launcher_main.exe`.

`wuwa-launcher-keep-on-screen` then polls `hyprctl clients` every 0.2 s for 120 s. It re-centers a matching window if less than 60% of it is on the AW, or if its left edge is within 40 px of the AW's left edge. It focuses, floats, moves and centers the window through Lua dispatch (`hl.dsp.focus`, `hl.dsp.window.move`, …), not the classic `focuswindow`. Overrides: `WUWA_KEEP_MONITOR` (a connector name or `desc:…`), `WUWA_KEEP_SECONDS`, `WUWA_KEEP_INTERVAL`.

It only touches the launcher, matched by its process (`launcher_main.exe`), never a fullscreen window or `Client-Win64-Shipping.exe`, and it exits as soon as the game client runs. Until 2026-12-02 a loose `"uther" in title` match also caught the game window (`Wuthering Waves  `, two trailing spaces, class `steam_app_default`). A fullscreen window sits at x = 0, so the script re-focused, floated and centered the game about 3 times a second for the rest of its 120 s, and each focus warped the cursor to the center of the screen.

It also moves Wine's untitled 160×20 `explorer.exe /desktop` window (class `steam_app_default`, top left of the AW) to `special:winestub`. The window is invisible but takes hover focus (`follow_mouse = 1`).

```bash
hyprctl -j clients | jq '.[] | select(.title == "Wuthering Waves" or (.class | contains("launcher_main"))) | {class, title, at, size, monitor}'
pgrep -af wuwa-launcher-keep-on-screen
WUWA_KEEP_SECONDS=30 ~/.local/bin/wuwa-launcher-keep-on-screen    # by hand, with the launcher open and the game closed
```

The same excerpt has the `vrr-game-content` rule, which marks `steam_app_*` and `gamescope` windows as game content. That's what turns on the AW's `vrr = 3` (G-Sync for fullscreen games only). The launcher matches `steam_app_default`. The game window is also class `steam_app_default` (checked 2026-12-02), so the rule covers it.

## While the game runs

- **Don't start or kill `hyprsunset`, or flip the colour transform (CTM).** On this NVIDIA + HDR setup that has hard-locked the game and forced a reboot. `hyprsunset` starts at login and stays up; set the colour temperature before launching. Alt+Shift+F1 (`toggle_night_light.sh`) dims the AW's backlight over DDC instead of changing Kelvin while the game runs.
- **Leave DLSS Frame Generation off** under Proton.
- **The FPS cap gets rewritten.** At launch the game rewrites `FrameRateLimit` in `GameUserSettings.ini` from the `CustomFrameRate` presets in `LocalStorage.db`, so editing the `.ini` by hand doesn't stick.
- **Lahai-Roi is CPU and streaming bound** (`FAsyncLoadingTh`), not GPU bound. Lowering graphics settings does little there.

## Session logger

[`wuwa-session-log`](wuwa-session-log) waits for `Client-Win64-Shipping` and writes CSV under `~/.local/state/wuwa/sessions/`: NVIDIA stats, CPU counters, the process's `%cpu` and RSS, and disk counters. It matches the process by name, so it works under Lutris too. It doesn't measure FPS.

Its summary is wrong. The column indexes are off and the sample count includes trailing metadata. Its disk reader also expects device names at the start of `/proc/diskstats` lines (they start with numbers), so it picks the wrong fields. If you use it, read the raw CSV: `gpu_util` is column 2, `cpu_total` 8, `cpu_iowait` 9 and `wuwa_cpu_pct` 10. Ignore its disk numbers.

## Retired: the Steam setup

From September to November the game ran as Steam app `3513350` with `proton-cachyos-slr`. Its anti-cheat (ACE) pushed the setup toward empty launch options and no MangoHud, overlays or wrappers. [`wuwa-boost`](wuwa-boost) re-applied `renice`/`ionice` to that Steam app's processes every two seconds. It finds them by `SteamGameId=3513350` in their environment, so it can't find the Lutris game. Its copy is kept for the record.

Still on disk, harmless: an empty `~/.local/share/Steam/steamapps/common/Wuthering Waves/` (4 KB, no manifest).

## Copies in this folder

| File | Live path |
|------|-----------|
| `wuwa-launcher-prelaunch` | `~/.local/bin/wuwa-launcher-prelaunch` |
| `webview2-workaround.sh` | `/mnt/games/Wuthering Waves/webview2-workaround.sh` |
| `wuwa-launcher-keep-on-screen` | `~/.local/bin/wuwa-launcher-keep-on-screen` |
| `hypr-user-rules.lua` | `~/.config/caelestia/hypr-user.lua` |
| `wuwa-session-log` | `~/.local/bin/wuwa-session-log` |
| `wuwa-boost` | `~/.local/bin/wuwa-boost` |

`hypr-user-rules.lua` is an excerpt. `lutris-settings-excerpt.yml` is `~/.local/share/lutris/games/wuwa-client-*.yml` with the home path replaced by `/home/<user>`. No game binaries, prefixes, session logs or account data are included.

## Related

- [TURZX USB stability](../TURZX-SCREEN/usb-stability/): slower panel uploads under GPU load.
- [Authentication dialogs](../Loging%20screen%20and%20logout%20button/authentication-on-right-monitor/): password prompts on the right monitor.
