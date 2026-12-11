# Desktop backup

## Start here

This is for anyone with a Linux desktop and a spare always-on box who wants real off-machine backups without babysitting them. Every night at 04:00 the PC wakes itself, backs up `$HOME` with [restic](https://restic.net/) to a small server over Tailscale, and goes back to sleep if nobody touched it.

- Runs at: 04:00 nightly. If the PC was shut down at 04:00, the backup runs once after the next boot.
- Check it: `desktop-backup snapshots` (lists what the server holds), `cat ~/.local/state/desktop-backup/last.json` (last run).
- Logs: `journalctl --user -u restic-backup`, and the root wake timer `journalctl -u backup-wake`.
- Restore a file: `desktop-backup restore latest --target /tmp/restore --include ~/path/to/file`.
- Browse a snapshot: `mkdir /tmp/snap && desktop-backup mount /tmp/snap`.
- Off-machine status: the Main PC card on the server's stats page shows the last backup, and the server emails a warning if 48 hours pass without one. See [Main PC card](../Main-PC-card/).

## Why

Added December 2026, the day the home server (trucserver, an old ASUS K45A laptop running Debian) came online. Before this, the only safety net was Snapper with `NUMBER_LIMIT=5`. That is about a day of rollback, and it lives on the same SSD it protects. Many of the ~60 repos in `~/Documents/Code` only had a remote on Cursor, or none. One dead SSD would have taken months of work and every agent's memory and session history with it.

## What shipped

| Piece | Where | What it does |
|---|---|---|
| `backup-wake.timer` (root) | desktop | Wakes the PC from suspend at 03:59 with an RTC alarm. A user timer can't: `WakeSystem=` needs `CAP_WAKE_ALARM`. |
| `backup-wake-mark` (root) | desktop | Writes `/run/backup-wake/stamp` as `woke` if the journal shows a resume in the last 3 minutes, otherwise `awake`. |
| `restic-backup.timer` (user) | desktop | Runs `desktop-backup` at 04:00, `Persistent=true`. |
| `desktop-backup` | desktop | Waits for the server, lists git-ignored paths, runs `restic backup ~`, writes `last.json`, then suspends again if the stamp says `woke` and the Caelestia lock screen is still up. |
| `git-ignored-excludes` | desktop | Walks every git repo under `$HOME` and prints what git ignores, so build output and dependency folders are skipped. Env files (`.env*`, `*.env`) are kept. |
| rest-server (Docker) | server | Receives the backup on `100.100.80.93:8000`, append-only, with its own login. |
| `restic-prune.timer` (user) | server | Sundays 13:00: keeps 7 daily, 5 weekly and 12 monthly snapshots, prunes the rest, then checks 2% of the data. |

### Choices worth knowing

- **Append-only server.** The desktop can add snapshots but can't delete or rewrite them, so ransomware or a bad `rm` script on the PC can't take the backups with it. Retention runs on the server, which has its own copy of the repo password.
- **Excludes are by "can it be regenerated".** Caches, Steam and games, VMs, SDKs, package stores and anything a repo's `.gitignore` covers are skipped. That took the first dry run from 150 GiB to about 85 GiB. A directory with a `.nobackup` file or a `CACHEDIR.TAG` is skipped too, so you can opt a folder out without editing anything.
- **Back to sleep only if we woke it.** If the PC was already on at 03:59 (gaming, a long job, T3 holding the sleep inhibitor), the stamp says `awake` and the backup leaves the PC alone. It also stays awake if you unlocked the screen during the run.
- **Plain HTTP inside the tailnet.** WireGuard already encrypts and authenticates the link. The server's firewall only accepts new connections on `tailscale0` (see [Trucserver firewall](../Trucserver-firewall/)), and the container port is bound to the Tailscale IP.

### Speed

The first full upload ran at about 4 to 5 MB/s, limited by the server's old 2.4 GHz Wi-Fi card, so it took several hours. Nightly runs only send changed chunks. The big SQLite files (T3 `statev2.sqlite`, Codex `thread_history_1.sqlite`) change every day, but restic splits files into content-defined chunks, so only the changed parts go over.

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
| Root units | `/etc/systemd/system/backup-wake.{service,timer}`, `/usr/local/libexec/backup-wake-mark` |
| Run state | `~/.local/state/desktop-backup/` (`last.json`, `last-run.err`, `git-ignored.excludes`, `lock`) |
| Server compose | trucserver `~/restic-server/compose.yaml` |
| Server repo | trucserver `~/backups/restic/desktop/` |
| Server prune units | trucserver `~/.config/systemd/user/restic-prune.{service,timer}` |

## Commands

```sh
# desktop
systemctl --user start restic-backup          # back up now
systemctl --user list-timers restic-backup.timer
systemctl list-timers backup-wake.timer
desktop-backup snapshots
desktop-backup stats latest
touch ~/some/folder/.nobackup                 # leave a folder out of future backups

# server (ssh trucserver)
cd ~/restic-server && docker compose ps
systemctl --user start restic-prune           # apply retention now
journalctl --user -u restic-prune
```

Reinstall the root units from this folder:

```sh
sudo install -D -m 755 system/backup-wake-mark /usr/local/libexec/backup-wake-mark
sudo install -m 644 system/backup-wake.service system/backup-wake.timer /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now backup-wake.timer
```

## Known gaps

- Only `$HOME` is backed up. `/etc` (Limine, fstab, the polkit and systemd tweaks) is not. Most of it is copied into this diary anyway.
- Live SQLite databases are copied as files while their apps may be writing to them. restic reads each file once, so a busy database can be captured mid-write. Agent state is the main exposure. Quitting T3 before bed avoids it.
- Root-owned or container-owned files under `$HOME` are unreadable to the backup. The two known ones are excluded in `restic-excludes`. Anything new shows up in `last.json` under `errors` and the run exits with code 3, which still counts as a backup.
- Caelestia's idle suspend follows Wayland idle inhibitors, not logind ones, so the backup's `systemd-inhibit` lock doesn't stop it. Its suspend timeout is an hour and a nightly run takes minutes, so in practice it never collides.

## Copies in this folder

| File | What it is |
|---|---|
| `desktop-backup` | Backup script and restic wrapper |
| `git-ignored-excludes` | Prints git-ignored paths as restic excludes |
| `restic-excludes` | Static exclude list (`~/.config/restic/excludes`) |
| `restic-backup.service`, `restic-backup.timer` | User units |
| `system/backup-wake.{service,timer}`, `system/backup-wake-mark` | Root wake timer and its marker script |
| `server/rest-server-compose.yaml` | Append-only rest-server container |
| `server/restic-prune.{service,timer}` | Weekly retention and check on the server |

## Related

- [Main PC card](../Main-PC-card/): backup status and the stale-backup email.
- [Journal black box](../Journal-black-box/): the other thing the server keeps for the desktop.
- [Trucserver firewall](../Trucserver-firewall/): why everything here is bound to Tailscale IPs.
- [Snapshots and recovery](../Snapshots-and-recovery/): the on-disk rollback that this complements.
