# Main PC card

## Start here

Open the [Main PC tab](https://trucserver.taila3d69a.ts.net:8443/#pc) over Tailscale to wake a gaming PC from a phone, check its backup and see live stats. The desktop opens no new port.

- Tap **Wake PC** once. The card reports when Sunshine is ready for Moonlight.
- Tap **Put PC to sleep** or **Shut down PC** twice within four seconds to confirm.
- The backup tiles show age, snapshot count and stored size. Stale backup alerts stay on the Server tab and in email.
- If sleep does nothing, check `systemctl --user status pc-remote-agent` on the desktop.

The [Home stats app](../Stats-app/) puts shared power above both tabs. The UPS load includes the server and desktop. Only the desktop has the USB cable, so readings pause when it sleeps or shuts down.

Below the controls, the PC tab shows CPU and GPU history, a thread grid, RAM, swap, storage, network rates and top programs. These samples stay in memory for up to an hour and never trigger alerts. When readings stop, the controls stay visible with the last sample time.

## Why

Added December 2026 with the home server. Waking already worked from a shell (`~/bin/wake-mainpc` on the server, Wi-Fi WoWLAN, proven by `~/bin/wake-test`), but that needs a terminal. The stats page was already the thing I open on my phone, so the controls went there.

## How it works

| Action | Path |
|---|---|
| Wake | The page POSTs `/api/pc/wake`. The server runs `~/bin/wake-mainpc`, which sends magic packets over direct Ethernet and Wi-Fi. Ethernet supports waking from shutdown. |
| Shut down | The page POSTs `/api/pc/shutdown`. The desktop agent closes Helium before running `systemctl poweroff`. |
| Sleep | The page POSTs `/api/pc/sleep`. The PC's `pc-remote-agent` long-polls `GET /api/pc/command` over Tailscale. The server hands it `suspend`, and the agent runs `systemctl suspend`. The PC opens no port, so its ufw rules stay as they are. |
| Awake? | Sunshine's port 47989 answers on the PC's Tailscale IP, or the agent polled in the last 75 seconds. |
| Backup | Newest file in the restic repo's `snapshots/` folder on the server, checked every 5 minutes. The repo size is recounted every 30 minutes. |
| Stale backup | A `backup_stale` warning goes into the page's events after 48 hours without a snapshot. It is in `MAIL_WARN_KINDS`, so it is emailed, and a second email says when backups resume. |

The page and desktop use two request checks.

- POSTs need an `X-Stats-Page: 1` header. A custom header forces a CORS preflight, which this server never answers, so a random web page open on a tailnet device can't trigger a wake or a sleep.
- The server accepts command polls, stats uploads and UPS uploads only from the desktop’s Tailscale IP.

## Live paths

Prefer the live files if the copies here drift.

| Piece | Live path |
|---|---|
| Card logic | trucserver `~/.local/share/server-stats/mainpc.py` |
| Hooks in the stats server | trucserver `~/.local/share/server-stats/statsd.py` (`import mainpc`, `/api/pc*` routes, `do_POST`, `backup_stale` in `MAIL_WARN_KINDS`) |
| Card markup, CSS, JS | trucserver `~/.local/share/server-stats/index.html` |
| Wake script | trucserver `~/bin/wake-mainpc` |
| Desktop agent | `~/.local/bin/pc-remote-agent`, `~/.config/systemd/user/pc-remote-agent.service` |
| Desktop stats and shared power | `~/.local/bin/pc-stats-push` and `~/.local/bin/ups-push` on the PC, with matching user units |
| Original pre-change copies | trucserver `~/.local/share/server-stats-backups/2026-12-11/` |

## Commands

```sh
# server
systemctl --user restart server-stats
curl -s http://100.100.80.93:9101/api/pc        # what the card shows

# desktop
systemctl --user restart pc-remote-agent pc-stats-push
curl -fsS http://100.100.80.93:9101/api/pc/stats
journalctl -t pc-remote-agent                    # each remote suspend is logged
```

## Copies in this folder

These are the original December 11 snapshots, before shutdown support and the new layout. See [Stats-app](../Stats-app/) for the current page and reporting agents.

| File | What it is |
|---|---|
| `mainpc.py` | Wake, sleep, awake detection, backup status, stale-backup alarm |
| `statsd-hooks.py` | The patch that wired `mainpc.py` into `statsd.py` (shows exactly which lines were added) |
| `card-snippet.html` | The card's CSS, markup and script as added to `index.html` |
| `pc-remote-agent`, `pc-remote-agent.service` | Desktop long-poll agent and its user unit |

## Related

- [Desktop backup](../Desktop-backup/): where the backup numbers come from.
- [Trucserver firewall](../Trucserver-firewall/): the page and APIs are reachable only over Tailscale.
