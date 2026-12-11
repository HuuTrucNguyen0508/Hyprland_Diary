# Journal black box

## Start here

For anyone whose desktop sometimes hard-freezes and comes back with no logs of the moment it died. The PC streams its systemd journal to the home server as it is written, so the last lines before a freeze, a power cut or a forced reset survive on another machine.

- Read the desktop's logs on the server: `ssh trucserver`, then `sudo journalctl -D /var/log/journal/remote` with the usual filters (`-b`, `-u`, `-t`, `--since`, `-p err`).
- Check the uploader on the PC: `systemctl status systemd-journal-upload`.
- Check the receiver: `ssh trucserver systemctl status systemd-journal-remote`.

## Why

Added December 2026. Several of this machine's worst bugs freeze it hard: the NVIDIA + HDR colour-matrix hang when hyprsunset starts mid-game, USB hub resets under GPU load, ntfs3 errors on the games partition. After a reset button press, the local journal often loses its last seconds because they were never flushed to disk. A copy on another machine has them. It also lets agents on the server read the desktop's logs while the desktop is asleep or off.

## What shipped

| Side | Piece | Setting |
|---|---|---|
| Desktop | `systemd-journal-upload.service` (part of the `systemd` package on Arch) | `URL=http://100.100.80.93:19532`, keeps its cursor in `/var/lib/systemd/journal-upload/state` |
| Desktop | Restart drop-in | `Restart=always`, `RestartSec=30`, no start limit, so it recovers after suspend and Wi-Fi drops |
| Server | `systemd-journal-remote.socket` (Debian package `systemd-journal-remote`) | Listens on `100.100.80.93:19532` only, `FreeBind=true` so it starts before Tailscale |
| Server | `systemd-journal-remote.service` | Plain HTTP (`--listen-http=-3`); WireGuard already encrypts the link |
| Server | `journal-remote.conf.d/limits.conf` | `SplitMode=host`, `MaxUse=4G` |

On first start the uploader sends the whole local journal (about 400 MB here), oldest first, then follows new entries live. While a big upload shares the server's slow Wi-Fi, catching up takes a while.

## Live paths

Prefer the live files if the copies here drift.

| Piece | Live path |
|---|---|
| Upload target | desktop `/etc/systemd/journal-upload.conf.d/trucserver.conf` |
| Upload restart policy | desktop `/etc/systemd/system/systemd-journal-upload.service.d/restart.conf` |
| Receiver socket | server `/etc/systemd/system/systemd-journal-remote.socket.d/tailnet.conf` |
| Receiver command | server `/etc/systemd/system/systemd-journal-remote.service.d/http.conf` |
| Receiver limits | server `/etc/systemd/journal-remote.conf.d/limits.conf` |
| Stored journal | server `/var/log/journal/remote/remote-100.82.114.81.journal` (and rotated files) |

## Commands

```sh
# desktop: send a marker and find it on the server
logger -t blackbox-test "hello from the desktop"
ssh trucserver 'sudo journalctl -D /var/log/journal/remote -t blackbox-test -n 3'

# after a freeze: the previous boot's last minutes, read on the server
ssh trucserver 'sudo journalctl -D /var/log/journal/remote -b -1 -n 200'

# restart either end
sudo systemctl restart systemd-journal-upload
ssh trucserver 'sudo systemctl restart systemd-journal-remote.socket'
```

## Copies in this folder

| File | What it is |
|---|---|
| `desktop/journal-upload.conf` | Upload target (`/etc/systemd/journal-upload.conf.d/trucserver.conf`) |
| `desktop/restart.conf` | Upload restart drop-in |
| `server/journal-remote-socket-tailnet.conf` | Socket drop-in, Tailscale IP only |
| `server/journal-remote-service-http.conf` | Service drop-in, HTTP instead of HTTPS |
| `server/journal-remote-limits.conf` | Split by host, 4 GB cap |

## Related

- [Desktop backup](../Desktop-backup/): the nightly copy of `$HOME` on the same server.
- [Trucserver firewall](../Trucserver-firewall/): why the receiver only listens on the Tailscale IP.
- [Game memory logger](../Game-memory-logger/): the other tool for "what happened right before it died".
