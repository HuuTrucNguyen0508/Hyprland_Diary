# Caelestia launcher: Flow-style search

Super opens Caelestia's launcher. Stock it mostly finds apps. This overlay adds Flow Launcher vibes: type a filename, a calc, a URL, a window title, or a PATH binary, and Enter does the thing.

Aug 2026. Built in the Orca worktree `~/orca/projects/Hyprland_Laucnher` (typo kept; that is the real folder name). Since late November 2026 the live overlay is the `ws/nyx` worktree of that same repo, `~/orca/projects/ws-worktrees/nyx/shell` (last commit 2026-11-25, the Nyx launcher layout). It still has the Files, Extras, Runner, Windows and Actions services described here.

## Start here

**Who this helps:** Caelestia on Hyprland, wanting file/window/calc/URL/runner rows in the Super launcher without switching to Walker for every search.

**What Super does now (mixed list, top to bottom):**

| Kind | Example | Enter |
|------|---------|-------|
| Calc / convert | `2+2`, `100 USD to EUR` | copies result (`wl-copy`) |
| URL | `https://…` or `example.com` | opens in browser |
| Window | title / class match | focuses via Hyprland Lua dispatch |
| App | desktop entries (stock) | launches app |
| Runner | PATH binary, e.g. `btop` | Ghostty `-e` + wrap script |
| File | `base.yml` | `xdg-open` |
| Web | any query ≥2 chars | Google search row |

Inactive Elephant providers stay hidden (`1password`, `bitwarden`, `dnfpackages`, `niriactions`, `nirisessions`).

```bash
# Overlay must point at the working shell copy
readlink -f ~/.config/quickshell/caelestia
# expect: …/orca/projects/ws-worktrees/nyx/shell

# After QML / helper edits
qs -c caelestia kill; sleep 0.2; caelestia shell -d

# After Elephant config edits
systemctl --user restart elephant.service
```

## How it is wired

Caelestia loads `~/.config/quickshell/caelestia` over `/etc/xdg/quickshell/caelestia`. That path is a symlink into the Orca project `shell/`.

`AppList.qml` still does app search. On the default "apps" state it also fans the typed text out to four singletons:

1. `Extras` — Qalculator async, URL detect, Google row
2. `Windows` — `hypr_windows.py list` → `hyprctl -j clients`
3. `Runner` — Elephant `runner` via `elephant_provider_query.py`
4. `Files` — Elephant `files` via `elephant_files_query.py`, with `fd` fallback on a short list of common roots (not full `$HOME`, that is too slow per keystroke)

Result order in code: calc/url head, then windows, apps, runner, files, then the Google tail.

### Window focus gotcha

Stock-style `hyprctl dispatch focuswindow` fails on this Hyprland 0.56 Lua stack. Focus uses:

```text
hyprctl dispatch 'hl.dsp.focus({ window = "address:0x…" })'
```

with a workspace switch fallback for special / other workspaces. See `assets/hypr_windows.py`.

### Runner / terminal gotcha

Ghostty treats args as config keys unless you pass `-e` before the wrap script. Runner launch is:

```text
<terminal> -e <shellDir>/assets/wrap_term_launch.sh <binary>
```

Without `-e` you get `cli:N:…: invalid field` and nothing useful runs.

## Live paths

Prefer these if diary copies drift.

| Piece | Live path |
|-------|-----------|
| Working Quickshell overlay | `~/orca/projects/ws-worktrees/nyx/shell` (branch `ws/nyx` of `~/orca/projects/Hyprland_Laucnher`) |
| Symlink Caelestia uses | `~/.config/quickshell/caelestia` → that `shell/` |
| Stock package (untouched) | `/etc/xdg/quickshell/caelestia` |
| Pristine backups + restore notes | `~/orca/projects/Hyprland_Laucnher/backups/` |
| Elephant files / providerlist / runner | `~/.config/elephant/` |
| Elephant daemon | `elephant.service` (user) |

## Rollback to stock launcher

```bash
rm -rf ~/.config/quickshell/caelestia
qs -c caelestia kill; sleep 0.2; caelestia shell -d
```

Optional: restore `files.toml` from a `*.bak-*` next to it, then `systemctl --user restart elephant.service`. The package under `/etc/xdg/…` was never edited. Full notes: [RESTORE.md](./RESTORE.md).

## After a caelestia-shell package update

Upstream QML under `/etc/xdg/quickshell/caelestia` can move. Re-copy stock into `shell/`, then re-apply the launcher patches (or rebase the overlay). Do not delete `backups/` first.

Caelestia 2.5+ config lists need `.values` before `.filter` / iteration. If Super then `>` shows an empty list, overlay `Actions.qml` is probably still calling `GlobalConfig.launcher.actions.filter(...)`. Stock uses `actions.values.filter(...)`. Same pattern hit `IdleMonitors.qml` (`idle.timeouts.values`).

The 8 October 2026 disk check found package `caelestia-shell 2.5.0-1` and the same overlay symlink. The live overlay already uses `.values` in actions, workspace icon lists, tray substitutions, and idle timeouts. A stale `utils/Icons.qml` can leave the tray icons blank while the chevron still draws. A stale actions service can leave the `>` action list empty. Check these stock-facing files as well as the custom launcher providers after an upgrade.

```bash
pacman -Q caelestia-shell
readlink -f ~/.config/quickshell/caelestia
rg -n '\.values' ~/.config/quickshell/caelestia/utils/Icons.qml ~/.config/quickshell/caelestia/modules/IdleMonitors.qml ~/.config/quickshell/caelestia/modules/launcher/services/Actions.qml
```

The live paths are `modules/launcher/services/Actions.qml`, `utils/Icons.qml`, and `modules/IdleMonitors.qml` inside the overlay. The diary stores `Actions.qml` under `services/` beside the provider snapshots. [Icons-excerpt.qml](compatibility/Icons-excerpt.qml) and [IdleMonitors-excerpt.qml](compatibility/IdleMonitors-excerpt.qml) show only the relevant live sections; they are not complete QML components. No package or shell restart was performed for this documentation check.

## Copies in this folder

Snapshots from the Aug 2026 worktree, with the actions and list-compatibility excerpts checked in October 2026. The repo is `~/orca/projects/Hyprland_Laucnher/`; the live code is its `ws/nyx` worktree, so these August snapshots may differ from it.

| Path here | What it is |
|-----------|------------|
| `AppList.qml` | Merge order + query fan-out |
| `services/*.qml` | Files, Extras, Runner, Windows, and Actions singletons |
| `compatibility/*.qml` | Excerpts of `.values` list access in Icons and IdleMonitors |
| `items/*.qml` | File / extra / result row UI |
| `assets/*.py` | Elephant helpers + Hyprland window list/focus |
| `elephant/*.toml` | Live Elephant config snapshot |
| `RESTORE.md` | Rollback steps |
| `project-README.md` | Short README from the Orca worktree |

## Related

- [Editor special workspace](../Editor-special-workspace/) records the separate Super+C toggle and current T3 Code app.

- [Orca theme + Caelestia](../Orca-ide-theme-error/) — Fish OSC vs Orca/Cursor terminals (separate issue)
- [Logout button](../Loging%20screen%20and%20logout%20button/logout-button/) — same Hyprland Lua dispatch world (`hl.dsp.*`)
