# Philips 3-in-1 purifier from the desktop

## Start here

This entry helps if you own a Philips 3-in-1 air purifier, fan and heater (AMF870 here; the AMF765 and other Air+ models use the same protocol) and want to control it from a Linux PC without the phone app or a Home Assistant install.

- `Alt+F3` opens the Purifier Knob popup (below). `Alt+Shift+F3` opens the older fuzzel menu with the same controls.
- `purifier <command>` does the same from a terminal. `purifier status` prints the room readings.
- `purifier-watch.service` keeps a live copy of the device state so `status` answers at once.

Sanity check:

```sh
systemctl --user status purifier-watch.service   # "observing <ip>" in the log
purifier status                                  # answers in well under a second
```

## Opening

Added November 2026. The purifier sits on the same Wi-Fi as the PC and speaks encrypted CoAP on UDP 5683. No cloud account, pairing or token is needed on the LAN. The [`aioairctrl`](https://github.com/kongo09/aioairctrl) library handles the encryption; the key map for this model comes from the Home Assistant integration [`kongo09/philips-airpurifier-coap`](https://github.com/kongo09/philips-airpurifier-coap) (`PhilipsAMF870` in `philips.py`, `PhilipsApi.NEW2_*` in `const.py`).

## What shipped

### Commands

| Command | Effect | Device key |
| ------- | ------ | ---------- |
| `on`, `off`, `toggle` | Power | `D03102` 1 / 0 |
| `auto`, `sleep`, `turbo` | Fan mode (also powers on) | `D0310C` 0 / 17 / 18 |
| `speed 1`..`10` | Manual fan speed | `D0310C` 1..10 |
| `fan`, `circulate`, `heat` | Function | `D0310A` 1 / 2 / 3 |
| `temp 1`..`37` | Heater target in °C | `D0310E` |
| `swing off` or `30`..`350` | Oscillation angle, step 5 | `D0320F` (0 is off) |
| `timer off`, `30m`, `1h`..`12h` | Switch-off timer | `D03110` 0, 1, 2..13 |
| `light`, `beep` `on`/`off` | Display light, button beep | `D0312D`, `D03130` 100 / 0 |
| `lock on`/`off` | Child lock | `D03103` 1 / 0 |
| `sensors`, `autoplus` `on`/`off` | Standby sensors, Auto+ AI | `D03134`, `D03180` 1 / 0 |
| `raw KEY=INT ...` | Anything else | |
| `status [--json]` | Readings and settings | |
| `find` | Rescan the LAN, save the new IP | |

Readings in `status`: room temperature `D03224` (tenths of °C), humidity `D03125`, PM2.5 `D03221`, allergen index `D03120`, gas `D03122`, filter hours left `D0540E` of `D05408`, pre-filter clean-in hours `D0520D`, error code `D03240`.

### Why a watcher service

Writes are fast: the device acknowledges a control POST in 20 to 200 ms. Reads are not. The device ignores a plain GET of `/sys/dev/status` and only answers an observe request, and it answers on its next push, which can be anywhere from a fraction of a second to over 30 s away.

UFW made that worse. Conntrack forgets an unanswered UDP flow after 30 s (`nf_conntrack_udp_timeout`), so a late reply counts as new inbound traffic and UFW drops it. The kernel log showed it:

```
[UFW BLOCK] IN=wlan0 SRC=192.168.1.46 ... PROTO=UDP SPT=5683 DPT=46706 LEN=2300
```

So `purifier watch` does what the Home Assistant integration does: it keeps one observation open and writes every push to `~/.local/state/philips-air/status.json`.

| Step | Interval | Why |
| ---- | -------- | --- |
| Re-register the observation until the first push lands | 25 s | Stays under the 30 s unreplied conntrack timeout on the same socket |
| Unencrypted `GET /sys/dev/info` on the same socket | 60 s | Answered at once; proves the device is up and keeps the flow inside the 120 s stream timeout when nothing changes |
| Reconnect | after 3 missed pings, or when the device ends the observation | Seen once in testing; the watcher came back by itself |
| Rediscover by IP | when the saved IP stops answering | Probes `/sys/dev/info` on the /24 and matches `modelid` AMF870 |

Every write from the CLI makes the device push to the watcher, so the cache reflects a change within about a second. `status` falls back to a live read (up to a minute) when the cache is older than 10 minutes.

No firewall rule was added. The 224-byte packets the device sends to UDP 5683 every few minutes are still blocked; they are announcements, not replies.

## Purifier Knob popup

![Purifier Knob](purifier-knob/screenshot.png)

A Quickshell popup in the same family as the Light Knob and HDR Knob popups: anchored to the top of the focused monitor, coloured from Caelestia's live `scheme.json`, closed with Esc or a click outside. The design is direction B, "Sweep", picked from three mockups by Claude Fable; the spec lives in `~/Documents/Code/Purifier_Knob/design/DESIGN.md`.

The dial is the tower seen from above. The wedge's angle is the swing, its length is the fan speed, and it turns orange when heating. The heat colour is the scheme's `error` hue turned 25 degrees toward orange, so it stays warm with any wallpaper but never reads as a fault. Off shows a dashed outline; "No signal" replaces the state after 10 minutes without an update, and the power button turns into Reconnect (restarts `purifier-watch.service`).

| Input | Effect |
| ----- | ------ |
| Drag on the dial | Swing angle, in 5 degree steps, off below 20 |
| Wheel on the dial | Fan speed one step |
| Left, Right (Shift: 3 steps) | Speed along Sleep, 1 to 10, Turbo |
| 1 to 9, 0 | Speed 1 to 9, and 10 |
| A, S, T | Auto, sleep, turbo |
| F, C, H | Fan, circulate, heat |
| Up, Down (Shift: 5) | Heat target |
| PgUp, PgDn (Shift: 45) | Swing |
| W | Swing off, or back to 90 |
| Plus, Minus | Timer one stop longer or shorter |
| L, B, K | Light, beep, child lock |
| Space or O | Power |
| R | Reconnect, when stale |
| Esc, Enter | Close (on release) |

How it talks to the device:

- It reads `~/.local/state/philips-air/status.json` (watched, and polled every second because the watcher replaces the file by rename).
- A click shows the new value at once and writes it 300 ms later as one `purifier raw KEY=INT ...` call, so a drag sends one write when it settles. One write runs at a time; the latest values win.
- The shown value is held until a newer cache snapshot confirms it. A failed write rolls back only the values it still owns.
- Closing hides the popup at once but lets a queued write finish before quitting. `Alt+F3` while open closes it through Quickshell IPC (`qs -p ... ipc call purifier toggle`).

Testing without a compositor: `preview/preview.qml` renders the card offscreen with a mock controller.

```sh
cd ~/Documents/Code/Purifier_Knob
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  qml6 preview/preview.qml -- ~/.local/state/philips-air/status.json ~/.local/state/caelestia/scheme.json "$PWD/preview/png"
```

Two QML traps hit while building it: an `id: right` resolves to `Item.right` (the anchor line) inside delegates, and a property named `onSomething` is parsed as a signal handler, so colours named `onAccent` silently rendered black.

## Live paths

Prefer live paths if the copies drift.

| Piece | Path |
| ----- | ---- |
| CLI, menu and watcher | `~/.local/bin/purifier` |
| Python venv (`aioairctrl` 0.3.1, `aiocoap` 0.4.17) | `~/.venvs/philips-air` |
| Saved device address | `~/.config/philips-air/config.json` (falls back to `192.168.1.46`) |
| State cache | `~/.local/state/philips-air/status.json` |
| User unit | `~/.config/systemd/user/purifier-watch.service` |
| Popup (QML, launcher, design, preview) | `~/Documents/Code/Purifier_Knob/` |
| `Alt+F3` / `Alt+Shift+F3` binds | `~/.config/caelestia/hypr-user.lua` |

## Commands

```sh
uv venv ~/.venvs/philips-air && uv pip install --python ~/.venvs/philips-air/bin/python aioairctrl
systemctl --user daemon-reload && systemctl --user enable --now purifier-watch.service
systemctl --user restart purifier-watch.service
journalctl --user -u purifier-watch -f
hyprctl reload
```

Find the device the first time (or after a router change):

```sh
purifier find
```

A DHCP reservation for the purifier on the router saves a rescan after a lease change.

## Copies in this folder

| File | What it is |
| ---- | ---------- |
| `purifier` | Snapshot of `~/.local/bin/purifier` |
| `purifier-watch.service` | Snapshot of the user unit |
| `hypr-user-binds.lua` | The `Alt+F3` and `Alt+Shift+F3` binds from `hypr-user.lua` |
| `purifier-knob/` | Snapshot of the popup: `shell.qml` (controller), `Dashboard.qml` (card), `Dial.qml`, `Chip.qml`, `KnobSlider.qml`, `state.js`, the `purifier-knob` launcher and a render |

## Related

- Light Knob and HDR Knob (`Alt+F1`, `Alt+F2`): the sibling popups this one copies its card, slider and focus grab from.
- [Speedtest widget](../Speedtest-widget/): another hotkey plus a cached state file, read by the TURZX dashboard. The purifier cache could feed a TURZX card the same way.
- [Administrative dialogs](../Loging%20screen%20and%20logout%20button/authentication-on-right-monitor/): other `hypr-user.lua` binds.
