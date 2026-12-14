# Shared UPS

## Start here

For anyone running two Linux machines off one small UPS with a single USB data cable. The cable goes to the machine that is always on, which runs NUT as the primary. The other machine follows it over the network as a secondary, so both shut down cleanly when the battery runs low.

Here the UPS is a Green Cell (USB `0001:0000`, "MEC0003", reports Ippon, driver `nutdrv_qx`). It powers trucserver (a Debian laptop with no battery) and the gaming PC (CachyOS).

- Live readings: the Shared UPS card at the top of the [Home stats app](../Stats-app/).
- Quick check from either machine: `upsc greencell@100.100.80.93 ups.status` prints `OL` on mains, `OB` on battery, `OB LB` when low.
- Power cuts, low battery and UPS read errors land in the stats page events and are emailed.

## Why

From December 11 to 14, 2026 only the PC was on the UPS and held the USB cable. A user service on the PC (`ups-push`) sent readings to the stats page. On December 14 the server went on the same UPS and the cable moved to the server. The PC sleeps a lot, and while it slept nothing read the UPS, so a cut would have gone unnoticed. The server never sleeps.

## How it works

| Piece | Where | What it does |
|---|---|---|
| Driver | trucserver `nut-driver@greencell` | Reads the UPS over USB |
| `upsd` | trucserver `nut-server`, listens on `127.0.0.1` and `100.100.80.93` port 3493 | Serves readings. The tailnet-only firewall keeps the LAN out. |
| `upsmon` primary | trucserver `nut-monitor`, user `upsmon-local` | On low battery it raises forced shutdown, waits for the PC (`HOSTSYNC 15`), then runs `shutdown -h +0`. The laptop has no battery, so it must go down before the UPS does. |
| `upsmon` secondary | PC `nut-monitor`, user `upsmon-mainpc`, `MODE=netclient` | Shuts the PC down when the primary says so. Its driver and `upsd` are disabled. |
| Stats page | trucserver `~/.local/share/server-stats/ups.py` | Reads `upsd` on `127.0.0.1` every 5 s, logs `power` events (emailed), keeps `ups_state.json` so a restart doesn't repeat events |

Events the page logs: power cut, power back (with time on battery, or a note that the server shut down before power returned), battery low, battery needs replacing, overload, the server shutting down on battery, and the server losing or regaining the UPS for more than 30 s.

## Setup notes

- NUT 2.8.1 on Debian 13 refused to start with this UPS: `Can't autodetect number of battery packs [-1/26.80]`, then `Initial battery charge undetermined`. Adding `default.battery.voltage.nominal = 24` to `ups.conf` fixed it. NUT 2.8.5 on the PC never needed it.
- `battery.charge` and `battery.runtime` are estimates from `runtimecal = 300,100,600,50`, which was never measured. Treat "about 20 min left" as a guess.
- Debian's `62-nut-usbups.rules` already covers `0001:0000`, so no custom udev rule was needed.
- On the PC, a suspend used to reset the UPS USB link and `nutdrv_qx` never reopened it. A system-sleep hook restarted the driver. The PC no longer runs the driver, so that hook was moved to `/etc/nut.bak-20261214/`.
- The upsmon passwords are random hex in the live files (`/etc/nut/upsd.users` and `upsmon.conf`, mode 640 root:nut). The copies here have them removed.

## Commands

```sh
# trucserver
systemctl status nut-driver@greencell nut-server nut-monitor
upsc greencell@localhost
journalctl -u nut-monitor -f

# PC
systemctl status nut-monitor
upsc greencell@100.100.80.93
```

## Roll back

To put the cable back on the PC: on trucserver, `sudo systemctl disable --now nut-monitor nut-server nut-driver@greencell`; on the PC, restore `/etc/nut.bak-20261214/` over `/etc/nut/`, move `nut-greencell-resume` back to `/usr/lib/systemd/system-sleep/`, enable `nut-driver@greencell nut-server nut-monitor`, and re-enable `ups-push`. The stats server would also need the old `ups.py` and `/api/pc/ups` route from `~/.local/share/server-stats-backups/2026-12-14-ups-on-server/`.

## Copies in this folder

| File | What it is |
|---|---|
| `trucserver-nut/` | Server `/etc/nut` files, passwords removed |
| `ups.py` | Stats page UPS reader and power events |
| `ups-push`, `ups-push.service` | Retired PC agent that sent readings while the cable was on the PC |

## Related

- [Home stats app](../Stats-app/)
- [Main PC card](../Main-PC-card/)
- [Trucserver firewall](../Trucserver-firewall/)
