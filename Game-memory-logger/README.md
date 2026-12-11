# Game memory logger

Start here: this helps if your PC crashes or a game gets killed after a long session and the logs only say "out of memory" without naming what used it. A small user service writes the top memory users to a file once a minute, but only while a game runs.

- Service: `game-memlog.service` (user unit, starts at login)
- Logs: `~/.local/state/game-memlog/YYYY-MM-DD.log`, kept 14 days
- Last snapshot: `game-memlog show`
- Restart: `systemctl --user restart game-memlog.service`

## Why it exists

On 2 December 2026 the PC died at 22:18 after about four hours of Zenless Zone Zero. The kernel log showed this chain:

1. RAM (29.4 of 32.7 GB) and zram swap (30 of 30 GB) both passed 90%.
2. `systemd-oomd` killed the game's Steam scope, as it should.
3. While the game closed, the NVIDIA 620.73.04 driver hit a general protection fault in `btreeUnlink` inside `nvidia_close`. A fault in kernel code takes the whole machine down.

The driver had already logged `dmaAllocMapping_GM107: can't update VA space` an hour earlier, the same error as an earlier ZZZ freeze on 22 November. The driver was updated to 620.85.02 the same night.

The game held only about 40% of the memory (12.4 GB RAM, 11.6 GB swap). The other 35 GB or so belonged to something else, and nothing recorded what. `systemd-oomd` names only its top candidate. This logger fills that gap.

## What it does

The service is one bash loop that sleeps 60 seconds between checks. It counts a game as running when it finds any of:

| Check | Catches |
| --- | --- |
| an `app-steam-app<id>-*.scope` cgroup | Steam games, native or Proton |
| a `gamescope` process | games launched through gamescope |
| a `wineserver` process | Lutris and other Wine games (Wuthering Waves) |

When none of these match, it writes nothing. When one does, it appends a snapshot like this one (numbers made up from the crash night):

```
=== 2026-12-02 22:31:56  game: steam app 4162040
ram used 29.4G / 30.4G (avail 1.1G)   swap used 28.2G / 30.4G
cgroups (ram + swap):
    23.9G  app-steam-app4162040-59941.scope (12.3G ram, 11.6G swap)
     5.0G  t3code-claude-496b0430.scope (5.0G ram, 0.0G swap)
     ...
processes by name (rss + swap, summed):
     4.5G  java (x5)
     ...
```

The cgroup list shows leaf cgroups only (services, app scopes, agent scopes, Docker containers), so nothing is counted twice. The process list adds up RSS and swap per process name. Shared pages count once per process, so treat those totals as rough.

After each snapshot it runs `sync -d` on the log, so the last minute before a hard crash is on disk.

It runs at `Nice=19` with idle CPU and I/O scheduling. A snapshot takes about 0.2 s; between games it only runs two `pgrep` calls a minute.

## Reading the log after a crash

```bash
game-memlog show                                  # last snapshot written
ls ~/.local/state/game-memlog/                    # one file per day
grep -A16 '^=== 2026-12-02 22:1' ~/.local/state/game-memlog/2026-12-02.log
```

Compare snapshots from early and late in the session. A cgroup that keeps growing is the leak.

Check for the NVIDIA error from the same night:

```bash
journalctl -b -1 -k | grep -E "can't update VA space|btreeUnlink|Xid"
```

## Commands

```bash
game-memlog once          # write a snapshot now, game or not (for testing)
game-memlog show          # print the last snapshot
systemctl --user status game-memlog.service
systemctl --user restart game-memlog.service
systemctl --user disable --now game-memlog.service
```

## Live paths

Prefer the live paths if the copies here drift.

| Piece | Path |
| --- | --- |
| Script | `~/.local/bin/game-memlog` |
| User unit | `~/.config/systemd/user/game-memlog.service` |
| Logs | `~/.local/state/game-memlog/` |

## Copies in this folder

| File | What it is |
| --- | --- |
| `game-memlog` | the script (loop, snapshot, `once`, `show`) |
| `game-memlog.service` | the systemd user unit |

## Related

- [Wuthering Waves](../Wuthering-Waves/): the Lutris game, caught by the `wineserver` check
- [Snapshots and recovery](../Snapshots-and-recovery/): rolling back a bad driver update
