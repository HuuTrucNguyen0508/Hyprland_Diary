# Login screen monitor mismatch

SDDM put the password field on the wrong physical monitor. Hyprland was fine after login; only the greeter was wrong.

Aug 2026. After login, Hyprland had DP-3 left and HDMI right. At the SDDM password screen I had to move *right* to reach the physically *left* monitor.

Not the Caelestia session drawer (Hyprland only). See [logout button](../logout-button/).

**November 2026 update.** The monitors changed: an Alienware AW3426DW (3440×1440) on DP-3 is now left/main, and the ASUS VG27WQ (2560×1440) moved to DP-2 on the right. The Samsung on HDMI-A-1 is gone. The staged greeter file still described the August pair (ASUS on DP-3, Samsung on HDMI-A-1), so it had no entry for the AW at all. On 29 November it was rewritten for the new pair; see [Rebuilding the file for new monitors](#rebuilding-the-file-for-new-monitors).

## Start here

Greeter runs `kwin_wayland` as `sddm`, not Hyprland. Without a greeter layout, kwin follows DRM order: HDMI enumerated before DP-3 on this NVIDIA box → greeter primary on the wrong screen.

**Fix:** `/var/lib/sddm/.config/kwinoutputconfig.json` pins DP-3 at `(0,0)`.

```bash
~/.local/bin/caelestia-sddm-monitors   # sudo; copies staged JSON into /var/lib/sddm/.config/
```

Log out and confirm password UI is on DP-3 (left). If Plasma overwrote the file, re-run the helper.

| Piece | Detail |
|--------|--------|
| Greeter | SDDM Wayland + `kwin_wayland`, theme `folio` (`pixie-caelestia` before 2026-11-25) |
| Monitors (Aug 2026) | DP-3 2560×1440 left `(0,0)`; HDMI-A-1 1920×1080 right `(2560,0)` |
| Monitors (Nov 2026) | DP-3 AW3426DW 3440×1440 left `(0,0)`; DP-2 VG27WQ 2560×1440 right `(3440,0)` |
| GPU | NVIDIA RTX 4070 SUPER |

Hyprland layout in August (`~/.config/caelestia/hypr-user.lua`; the [copy here](hypr-user.lua) is the November version, which matches monitors by `desc:`):

```lua
hl.monitor({ output = "DP-3", position = "0x0", ... })
hl.monitor({ output = "HDMI-A-1", position = "2560x0", ... })
```

## Cause

On this machine both outputs sit on NVIDIA `card1`:

```text
card1-HDMI-A-1  connected   (enumerated first)
card1-DP-3      connected
```

Things that do not help on Wayland SDDM:

- `xrandr` / `/usr/share/sddm/scripts/Xsetup`
- `PrimaryScreen=` in `sddm.conf`

## Fix: `kwinoutputconfig.json` for the greeter

| Monitor | Position | Priority | Role |
|---------|----------|----------|------|
| DP-3, AW3426DW (Nov 2026) | `(0,0)` | 1 | Left / primary |
| DP-2, VG27WQ (Nov 2026) | `(3440,0)` | 2 | Right / secondary |

In August the same table was DP-3 (the ASUS, then) at `(0,0)` and HDMI-A-1 (a 1080p Samsung) at `(2560,0)`.

Installed at:

```text
/var/lib/sddm/.config/kwinoutputconfig.json
```

Staged copy:

```text
~/.local/share/caelestia-sddm-kwinoutputconfig.json
~/.local/bin/caelestia-sddm-monitors
```

### Rebuilding the file for new monitors

KWin matches each `outputs` entry by `edidIdentifier` and `edidHash`, then `connectorName`. `edidHash` is the MD5 of the raw EDID, and `edidIdentifier` is `<PNP id> <product code> <serial> <week> <year> <model year>` decoded from it. The model year is 0 for both monitors here, so the snippet prints a literal 0. KWin can match on a unique `edidIdentifier` alone, so a wrong hash is not always visible at the greeter, but keep both correct. Both come from sysfs without root:

```bash
for c in /sys/class/drm/card1-*; do [ "$(wc -c < "$c/edid")" -gt 0 ] && echo "${c##*/card1-} $(md5sum < "$c/edid" | cut -c1-32)"; done   # sysfs reports size 0, so test -s does not work
python3 -c '
import struct,sys
e=open(sys.argv[1],"rb").read(); v=struct.unpack(">H",e[8:10])[0]
print("".join(chr(((v>>s)&31)+64) for s in (10,5,0)), struct.unpack("<H",e[10:12])[0], struct.unpack("<I",e[12:16])[0], e[16], e[17]+1990, 0)
' /sys/class/drm/card1-DP-3/edid
```

The check that the formula is right: the ASUS entry KWin wrote itself in August (`AUS 10027 0 24 2024 0`, hash `5d1473b1…`) matches what these commands print for DP-2 today. The AW comes out as `DEL 41694 808669009 30 2026 0`. Modes use millihertz (`279962` for 279.962 Hz), the same numbers `hyprctl monitors` shows. The `setups` block lists outputs by index, with the AW at `(0,0)` priority 1 and the ASUS at `(3440,0)` priority 2.

The staged file is edited as your user; installing it into `/var/lib/sddm/.config/` needs root:

```bash
pkexec ~/.local/bin/caelestia-sddm-monitors ~/.local/share/caelestia-sddm-kwinoutputconfig.json
```

Pass the path: under `pkexec`, `$HOME` is root's, so the helper's default source path would point at `/root`. The August file is kept beside the staged copy as `caelestia-sddm-kwinoutputconfig.json.bak-hdmi-2026-11-29`.

Greeter colours/wallpaper: [pixie-sddm](../../Caelestia_theme_sync/pixie-sddm/).

## Config map

| Concern | Path |
|---------|------|
| SDDM theme / Wayland greeter | `/etc/sddm.conf`, `/etc/sddm.conf.d/10-wayland-matugen.conf` |
| Greeter monitor layout | `/var/lib/sddm/.config/kwinoutputconfig.json` |
| Hyprland monitor positions | `~/.config/caelestia/hypr-user.lua` |
| Greeter layout helper | `~/.local/bin/caelestia-sddm-monitors` |

## Pitfalls

- Focusing DP-3 for the Caelestia session drawer does not fix the greeter. Different compositor, different config.
- Match greeter positions to Hyprland (`0x0` + `3440x0` now; `0x0` + `2560x0` in August). Do not copy Plasma scale unless you want that at login.
- Pixie `Main.qml` uses a fixed `1920×1080` root size. kwin still places that surface from the greeter primary/output layout.

## Copies in this folder

| File | Live path |
|------|-----------|
| `caelestia-sddm-monitors` | `~/.local/bin/caelestia-sddm-monitors` |
| `caelestia-sddm-kwinoutputconfig.json` | `~/.local/share/caelestia-sddm-kwinoutputconfig.json` |
| `10-wayland-matugen.conf` | `/etc/sddm.conf.d/10-wayland-matugen.conf` |
| `hypr-user.lua` | `~/.config/caelestia/hypr-user.lua` |
