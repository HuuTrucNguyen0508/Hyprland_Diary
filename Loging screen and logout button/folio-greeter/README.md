# Folio: a login screen that follows the desktop

## Start here

This is for anyone who wants the SDDM login screen to match a live Caelestia desktop (same wallpaper, same colours, same look) without letting a desktop program rewrite the code SDDM runs before anyone logs in.

Folio is the SDDM theme on this machine since 25 November 2026. It replaced the [Pixie fork](../../Caelestia_theme_sync/pixie-sddm/). It has two faces:

| Face | When it shows | Looks like |
|---|---|---|
| Folio | default; any light scheme; any shell style other than Nyx | the Caelestia wallpaper, the bar's islands, the home clock, and a sign-in sheet where the launcher would be |
| Nyx | the shell draws the Nyx style **and** the scheme is dark **and** SDDM lists at least one user | the Nyx lock screen, with its pixel sky art, and a way in |

If the Nyx face fails to load, or SDDM lists no users, Folio draws instead. A greeter must always leave a way to sign in.

The theme code lives in the local repo `~/Documents/Code/Kainos Rice` (`sddm/folio/` and `scripts/folio-sddm-*`). This folder is a snapshot of the parts that explain how it is wired.

Sanity checks, no root needed:

```bash
grep -h '^Current' /etc/sddm.conf /etc/sddm.conf.d/*.conf        # all three say folio
ls -la /usr/share/sddm/themes/folio                              # root:root, theme.conf.user -> /var/lib/folio-sddm/palette.conf
systemctl --user status folio-sddm-sync.service                  # active (running)
journalctl --user -u folio-sddm-sync.service -n 5 --no-pager     # "published /var/lib/folio-sddm … style=nyx"
grep -E '^(mode|style|keyboardLayout)=' /var/lib/folio-sddm/palette.conf
```

## How it is put together

The design rule: SDDM runs the theme's QML as the `sddm` user before login, so nothing the desktop user can write may end up as QML. Pixie broke that rule (its whole theme folder was chowned to the user so a sync script could rewrite it). Folio splits code from data:

| Piece | Path | Owner | Written by |
|---|---|---|---|
| Theme code (QML, fonts, Nyx art) | `/usr/share/sddm/themes/folio/` | `root:root`, files `0644` | `folio-sddm-setup` (sudo, by hand) |
| Default palette | `/usr/share/sddm/themes/folio/theme.conf` | root | setup |
| Live palette + wallpaper | `/var/lib/folio-sddm/palette.conf`, `background.jpg` | your user, `0755` dir, `0644` files | `folio-sddm-sync` |
| Link from theme to data | `/usr/share/sddm/themes/folio/theme.conf.user` → `/var/lib/folio-sddm/palette.conf` | root (the link) | setup |
| Theme selection | `/etc/sddm.conf.d/90-folio.conf` (`Current=folio` + install id) | root | setup |

SDDM reads `theme.conf.user` as plain INI on top of `theme.conf`, so the user-owned side can change colours and the background image, nothing else. The sync re-encodes the wallpaper as JPEG before publishing it, and Folio never imports files from `/var/lib/folio-sddm/`.

[`Main.qml`](Main.qml) is the whole face switch: it loads `nyx/NyxFace.qml` when the palette says `style=nyx` and `mode=dark` and there are users to list, otherwise `FolioFace.qml`. Because the choice is data, switching the desktop between styles never needs another sudo install.

### The sync

`folio-sddm-sync.service` (user unit) runs `~/.local/bin/folio-sddm-sync --watch`. Every two seconds it checks `~/.local/state/caelestia/scheme.json` and the current wallpaper, and when they change it publishes:

| Key | From |
|---|---|
| `mode`, `surface`, `onSurface`, `primary`, … | the Caelestia scheme's colours |
| `background` | the wallpaper, re-encoded to `/var/lib/folio-sddm/background.jpg` |
| `clockLuminance` | mean brightness of the clock area after a centred 16:9 crop, so the clock ink can flip on bright wallpapers |
| `style` | `nyx` when `rice_style.py` says the shell draws Nyx and the scheme is dark, else `folio` |
| `keyboardLayout` | the first `XkbLayout` in `/etc/X11/xorg.conf.d/00-keyboard.conf` (SDDM lists no layouts under Wayland) |

Files go out through temp files and atomic renames, palette last. Invalid input leaves the published files alone. `rice_style.py` is looked up next to the script, then in `~/.local/share/kainos-rice/`; without it the greeter stays Folio. The unit runs with `ProtectSystem=strict` and may write only `/var/lib/folio-sddm`. [`palette-example.conf`](palette-example.conf) is one published palette (it changes with every wallpaper, so it is an example, not a tracked copy).

Changes show the next time the greeter loads. Nothing restarts SDDM.

## Commands

Install or update the theme after changing `sddm/folio/` in Kainos Rice. This is the only sudo step:

```bash
cd ~/Documents/Code/"Kainos Rice"
sudo python3 scripts/folio-sddm-setup --user "$USER"     # or pkexec; prints a rollback command, keep it
```

It swaps the new tree in with an atomic `renameat2(RENAME_EXCHANGE)` (and refuses to run where that is unavailable instead of deleting the old theme), keeps the previous tree under `/usr/share/sddm/themes/.folio-backups/`, rewrites `90-folio.conf` with a new install id, and leaves `/var/lib/folio-sddm/` and `/etc/sddm.conf` alone. `--rollback <backup>` restores a backup, newest first, and refuses if the theme or drop-in changed since. `--root <dir>` rehearses the whole thing in a scratch tree without root.

Update the sync (no sudo):

```bash
install -Dm755 scripts/folio-sddm-sync ~/.local/bin/folio-sddm-sync
systemctl --user restart folio-sddm-sync.service
```

Preview without logging out (opens a window): `sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/folio`. The repo's tests (`python3 -m unittest tests.test_folio_sddm`, 19 tests) cover setup, rollback and sync in scratch roots; they passed on 29 November 2026.

## Pixie leftovers

These still exist after the switch and are easy to trip over.

- **`caelestia-sddm-sync` in the wallpaper `postHook`** (`~/.config/caelestia/cli.json`). Until 29 November 2026 it still ran on every wallpaper change, found `/usr/share/sddm/themes/folio` not writable, printed an error and exited 1 without writing anything. It was removed from the hook that day; `folio-sddm-sync` does the real work. The previous `cli.json` is kept as `cli.json.bak-sddm-posthook-2026-11-29`.
- **If you run `caelestia-sddm-sync` by hand, its error tells you to "re-run caelestia-sddm-folio-setup". Don't.** `~/.local/bin/caelestia-sddm-folio-setup` is the October installer. It `rm -rf`s the theme folder, copies the source back in, and chowns the whole tree to your user, which undoes the code/data split above. Use `folio-sddm-setup` from Kainos Rice.
- **`caelestia-sddm-sync.service`** is disabled and should stay that way.
- **`/usr/share/sddm/themes/pixie-caelestia/`** is still user-owned on disk. SDDM no longer selects it and nothing updates it. Kainos Rice's setup deliberately does not touch it.

## Live paths

Prefer these if the copies drift.

| Piece | Live path |
|---|---|
| Theme source and tests | `~/Documents/Code/Kainos Rice/sddm/folio/`, `tests/test_folio_sddm.py` |
| Installed theme | `/usr/share/sddm/themes/folio/` |
| Palette and wallpaper data | `/var/lib/folio-sddm/` |
| Sync script and unit | `~/.local/bin/folio-sddm-sync`, `~/.config/systemd/user/folio-sddm-sync.service` |
| Shell style rule | `~/.local/share/kainos-rice/rice_style.py` |
| Theme selection | `/etc/sddm.conf.d/90-folio.conf` (also `10-wayland-matugen.conf` and `/etc/sddm.conf`) |
| Greeter monitor layout (separate) | `/var/lib/sddm/.config/kwinoutputconfig.json` |

## Copies in this folder

| File | Live path |
|------|-----------|
| `folio-sddm-sync` | `~/.local/bin/folio-sddm-sync` |
| `folio-sddm-sync.service` | `~/.config/systemd/user/folio-sddm-sync.service` |
| `folio-sddm-setup` | `~/Documents/Code/Kainos Rice/scripts/folio-sddm-setup` |
| `Main.qml` | `/usr/share/sddm/themes/folio/Main.qml` |
| `theme.conf` | `/usr/share/sddm/themes/folio/theme.conf` |
| `90-folio.conf` | `/etc/sddm.conf.d/90-folio.conf` |

`palette-example.conf` is a sample of `/var/lib/folio-sddm/palette.conf` from 29 November 2026.

## Related

- [Pixie SDDM follows Caelestia](../../Caelestia_theme_sync/pixie-sddm/): the theme this replaced, and why its user-owned tree was a problem.
- [Login screen monitor mismatch](../login-screen-monitor-mismatch/): which screen the greeter draws on. That is KWin's output config, separate from the theme.
- [Logout button](../logout-button/): getting back to this greeter from the desktop.
