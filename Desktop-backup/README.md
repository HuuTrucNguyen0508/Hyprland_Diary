# Desktop backup

## Start here

This is for anyone with a Linux desktop and a spare always-on box who wants real off-machine backups without babysitting them. Once a day, when the PC goes idle for the night, it backs up `$HOME` with [restic](https://restic.net/) to a small server over Tailscale before it suspends. The screens are already off by then and stay off.

- Runs: when Caelestia's idle chain reaches suspend (60 min idle) and the last good backup is over 20 h old. An hourly fallback timer catches days that never get there (shutdowns, manual suspends) once the last backup is over 30 h old. Nothing ever wakes the PC for a backup.
- Check it: `desktop-backup snapshots` (lists what the server holds), `cat ~/.local/state/desktop-backup/last.json` (last run).
- Logs: `~/.local/state/desktop-backup/idle.log` (idle path), `journalctl --user -u restic-backup` (fallback timer).
- Restore a file: `desktop-backup restore latest --target /tmp/restore --include ~/path/to/file`.
- Browse a snapshot: `mkdir /tmp/snap && desktop-backup mount /tmp/snap`.
- Off-machine status: the Main PC card on the server's stats page shows the last backup, and the server emails a warning if 48 hours pass without one. See [Main PC card](../Main-PC-card/).

## Why

Added December 2026, the day the home server (trucserver, an old ASUS K45A laptop running Debian) came online. Before this, the only safety net was Snapper with `NUMBER_LIMIT=5`. That is about a day of rollback, and it lives on the same SSD it protects. Many of the ~60 repos in `~/Documents/Code` only had a remote on Cursor, or none. One dead SSD would have taken months of work and every agent's memory and session history with it.

## What shipped

| Piece | Where | What it does |
|---|---|---|
| Caelestia idle suspend action | desktop | `~/.config/caelestia/shell.json`, 3600 s timeout, now runs `backup-then-suspend` instead of `systemctl suspend`. |
| `backup-then-suspend` | desktop | Runs `desktop-backup --if-due 20`, waits for any running backup, then suspends only if the session is still locked and every monitor is still off. |
| `restic-backup.timer` (user) | desktop | Hourly fallback: `desktop-backup --if-due 30`. Never wakes the PC. |
| `desktop-backup` | desktop | Lists git-ignored paths, runs `restic backup ~` under a sleep inhibitor at idle priority, writes `last.json`. One run at a time (flock). |
| `git-ignored-excludes` | desktop | Walks every git repo under `$HOME` and prints what git ignores, so build output and dependency folders are skipped. Env files (`.env*`, `*.env`) are kept. |
| rest-server (Docker) | server | Receives the backup on `100.100.80.93:8000`, append-only, with its own login. |
| `restic-prune.timer` (user) | server | Sundays 13:00: keeps 7 daily, 5 weekly and 12 monthly snapshots, prunes the rest, then checks 2% of the data. |

### Choices worth knowing

- **Append-only server.** The desktop can add snapshots but can't delete or rewrite them, so ransomware or a bad `rm` script on the PC can't take the backups with it. Retention runs on the server, which has its own copy of the repo password.
- **Excludes are by "can it be regenerated".** Caches, Steam and games, VMs, SDKs, package stores and anything a repo's `.gitignore` covers are skipped. That took the first dry run from 150 GiB to about 85 GiB. A directory with a `.nobackup` file or a `CACHEDIR.TAG` is skipped too, so you can opt a folder out without editing anything.
- **No night wake.** The first version woke the PC at 03:59 with an RTC timer (`WakeSystem=true`) and suspended it again afterwards. I disabled it before it ever ran, because I didn't want the screens lighting up at night. A test afterwards (forced suspend, RTC wake 45 s later) showed Hyprland 0.57 keeps the monitors off after resume if they were off before the PC slept, and nothing lit up. A manual suspend with the screens on would still come back lit, though, and the idle-time backup needs no wake at all, so it stayed. The wake timer is disabled (`/etc/systemd/system/backup-wake.timer` is still on disk).
- **Sleep locks block suspend, even your own.** logind refuses a plain `systemctl suspend` while any block inhibitor is held, including ones from your own user: T3's "T3 desktop is running" and "Agents are working", and this backup's own lock. So the idle suspend never cuts a backup short, and it doesn't happen at all while T3 is open.
- **You come back mid-backup.** Moving the mouse turns the screens on (Caelestia's `dpms on` return action), and `backup-then-suspend` sees that and skips the suspend. The backup keeps going in the background at idle priority.
- **Plain HTTP inside the tailnet.** WireGuard already encrypts and authenticates the link. The server's firewall only accepts new connections on `tailscale0` (see [Trucserver firewall](../Trucserver-firewall/)), and the container port is bound to the Tailscale IP.

### Speed

The first full upload ran at about 4 to 5 MB/s, limited by the server's old 2.4 GHz Wi-Fi card, so it took several hours. Daily runs only send changed chunks. The big SQLite files (T3 `statev2.sqlite`, Codex `thread_history_1.sqlite`) change every day, but restic splits files into content-defined chunks, so only the changed parts go over.

## Secrets

Two passwords, both generated for this and stored in Proton Pass (vault `ENV_key`):

| Pass item | Used for | Local copy |
|---|---|---|
| Restic desktop backup repo (trucserver) | Encrypts the repo. Without it the backups can't be read. | desktop `~/.config/restic/repo-password`, server `~/.config/restic/desktop-repo-password` (both 0600) |
| Restic rest-server (trucserver) | HTTP login, user `desktop` | desktop `~/.config/restic/http-password`; bcrypt hash in the server's `~/backups/restic/.htpasswd` |

If the desktop dies, restore from any machine on the tailnet with restic, the URL `rest:http://100.100.80.93:8000/desktop/`, and those two Pass items.

## Live paths

Prefer the live files if the copies here drift.

| Piece | Live path |
|---|---|
| Backup script | `~/.local/bin/desktop-backup` |
| Git-ignore lister | `~/.local/bin/git-ignored-excludes` |
| Static excludes | `~/.config/restic/excludes` |
| User units | `~/.config/systemd/user/restic-backup.{service,timer}` |
| Idle hook | `~/.local/bin/backup-then-suspend`, called from `general.idle.timeouts` in `~/.config/caelestia/shell.json` (backup of the old file: `shell.json.bak-backup-then-suspend`) |
| Run state | `~/.local/state/desktop-backup/` (`last.json`, `last-run.err`, `idle.log`, `git-ignored.excludes`, `lock`) |
| Server compose | trucserver `~/restic-server/compose.yaml` |
| Server repo | trucserver `~/backups/restic/desktop/` |
| Server prune units | trucserver `~/.config/systemd/user/restic-prune.{service,timer}` |

## Commands

```sh
# desktop
desktop-backup                                # back up now
desktop-backup --if-due 20                    # back up only if the last one is over 20 h old
systemctl --user list-timers restic-backup.timer
tail ~/.local/state/desktop-backup/idle.log
desktop-backup snapshots
desktop-backup stats latest
touch ~/some/folder/.nobackup                 # leave a folder out of future backups

# server (ssh trucserver)
cd ~/restic-server && docker compose ps
systemctl --user start restic-prune           # apply retention now
journalctl --user -u restic-prune
```

## Known gaps

- Only `$HOME` is backed up. `/etc` (Limine, fstab, the polkit and systemd tweaks) is not. Most of it is copied into this diary anyway.
- Live SQLite databases are copied as files while their apps may be writing to them. restic reads each file once, so a busy database can be captured mid-write. Agent state is the main exposure. Quitting T3 before bed avoids it.
- Root-owned or container-owned files under `$HOME` are unreadable to the backup. The two known ones are excluded in `restic-excludes`. Anything new shows up in `last.json` under `errors` and the run exits with code 3, which still counts as a backup.
- Idle never reaches suspend while audio plays (`inhibitWhenAudio`) or an app holds a Wayland idle inhibitor (a fullscreen video). Those nights fall to the hourly fallback, which runs with the screens however they are.
- After a Caelestia update, check that `shell.json` still calls `backup-then-suspend`. If the action goes back to plain `systemctl suspend`, backups only happen through the fallback timer.

## Copies in this folder

| File | What it is |
|---|---|
| `desktop-backup` | Backup script and restic wrapper |
| `backup-then-suspend` | Caelestia idle suspend action: back up if due, then suspend |
| `caelestia-idle-snippet.json` | The `general.idle` block of `shell.json` |
| `git-ignored-excludes` | Prints git-ignored paths as restic excludes |
| `restic-excludes` | Static exclude list (`~/.config/restic/excludes`) |
| `restic-backup.service`, `restic-backup.timer` | User units |
| `server/rest-server-compose.yaml` | Append-only rest-server container |
| `server/restic-prune.{service,timer}` | Weekly retention and check on the server |

## Related

- [Main PC card](../Main-PC-card/): backup status and the stale-backup email.
- [Journal black box](../Journal-black-box/): the other thing the server keeps for the desktop.
- [Trucserver firewall](../Trucserver-firewall/): why everything here is bound to Tailscale IPs.
- [Snapshots and recovery](../Snapshots-and-recovery/): the on-disk rollback that this complements.
