# Main PC card

## Start here

For anyone who wants to wake their gaming PC from a phone and stream from it, without opening a port on the PC. The home server's stats page (`http://100.100.80.93:9101`, tailnet only) has a Main PC card with one button: Wake PC when the desktop sleeps, Put PC to sleep when it is awake. It also shows the nightly backup.

- Wake: tap Wake PC. The card says when the PC is awake and whether Sunshine is ready for Moonlight.
- Sleep: tap Put PC to sleep, then tap again within 4 seconds to confirm.
- Backup: last backup age, snapshot count and stored size. Red when no backup has landed in 48 hours.
- If sleep does nothing: `systemctl --user status pc-remote-agent` on the PC.

## Why

Added December 2026 with the home server. Waking already worked from a shell (`~/bin/wake-mainpc` on the server, Wi-Fi WoWLAN, proven by `~/bin/wake-test`), but that needs a terminal. The stats page was already the thing I open on my phone, so the controls went there.

## How it works

| Action | Path |
|---|---|
| Wake | The page POSTs `/api/pc/wake`. The server runs `~/bin/wake-mainpc`, which sends magic packets to the PC's Wi-Fi card (unicast with a pinned ARP entry plus broadcast, because a sleeping card can miss broadcasts). Wake works from sleep only, not from shutdown. |
| Sleep | The page POSTs `/api/pc/sleep`. The PC's `pc-remote-agent` long-polls `GET /api/pc/command` over Tailscale. The server hands it `suspend`, and the agent runs `systemctl suspend`. The PC opens no port, so its ufw rules stay as they are. |
| Awake? | Sunshine's port 47989 answers on the PC's Tailscale IP, or the agent polled in the last 75 seconds. |
| Backup | Newest file in the restic repo's `snapshots/` folder on the server, checked every 5 minutes. The repo size is recounted every 30 minutes. |
| Stale backup | A `backup_stale` warning goes into the page's events after 48 hours without a snapshot. It is in `MAIL_WARN_KINDS`, so it is emailed, and a second email says when backups resume. |

Two guards keep other things from pressing the buttons:

- POSTs need an `X-Stats-Page: 1` header. A custom header forces a CORS preflight, which this server never answers, so a random web page open on a tailnet device can't trigger a wake or a sleep.
- `/api/pc/command` answers only the PC's Tailscale IP, so nothing else can take its commands.

## Live paths

Prefer the live files if the copies here drift.

| Piece | Live path |
|---|---|
| Card logic | trucserver `~/.local/share/server-stats/mainpc.py` |
| Hooks in the stats server | trucserver `~/.local/share/server-stats/statsd.py` (`import mainpc`, `/api/pc*` routes, `do_POST`, `backup_stale` in `MAIL_WARN_KINDS`) |
| Card markup, CSS, JS | trucserver `~/.local/share/server-stats/index.html` |
| Wake script | trucserver `~/bin/wake-mainpc` |
| Desktop agent | `~/.local/bin/pc-remote-agent`, `~/.config/systemd/user/pc-remote-agent.service` |
| Pre-change copies | trucserver `~/.local/share/server-stats-backups/2026-12-11/` |

## Commands

```sh
# server
systemctl --user restart server-stats
curl -s http://100.100.80.93:9101/api/pc        # what the card shows

# desktop
systemctl --user restart pc-remote-agent
journalctl -t pc-remote-agent                    # each remote suspend is logged
```

## Copies in this folder

| File | What it is |
|---|---|
| `mainpc.py` | Wake, sleep, awake detection, backup status, stale-backup alarm |
| `statsd-hooks.py` | The patch that wired `mainpc.py` into `statsd.py` (shows exactly which lines were added) |
| `card-snippet.html` | The card's CSS, markup and script as added to `index.html` |
| `pc-remote-agent`, `pc-remote-agent.service` | Desktop long-poll agent and its user unit |

## Related

- [Desktop backup](../Desktop-backup/): where the backup numbers come from.
- [Trucserver firewall](../Trucserver-firewall/): the page and APIs are reachable only over Tailscale.
