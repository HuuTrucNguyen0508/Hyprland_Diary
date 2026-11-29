# JMTek USB microphone recovery

## Start here

This helps when a JMTek ME6 USB microphone appears in ALSA but its capture source disappears from PipeWire after login or a USB reconnect. The local recovery script was installed in September 2026. It selects the mono capture profile and makes that source the default.

```bash
pactl list short cards | rg 'usb-ME6'
pactl list short sources | rg 'usb-ME6'
systemctl --user status ensure-usb-mic.service --no-pager
journalctl --user -u ensure-usb-mic.service -b --no-pager
```

The 8 October check found the service enabled and successful at login. Its log said `source already present`; the mono capture source was visible. This verifies the successful login path, not a reproduction of the original boot race.

## Recovery behavior

The script targets USB device `0c76:5866`, with PipeWire card `alsa_card.usb-ME6_2866_721_MS_-3.7db_USB_AUDIO-00` and source `alsa_input.usb-ME6_2866_721_MS_-3.7db_USB_AUDIO-00.mono-fallback`.

It waits up to 45 seconds for the card. If the source exists, it selects that source as the default and exits. Otherwise it sets the card profile to `off`, waits one second, selects `input:mono-fallback`, and waits up to ten seconds for capture to return. A missing card or missing source returns failure.

The user unit waits three seconds and runs after PipeWire, pipewire-pulse, and WirePlumber. It is `Type=oneshot` with `RemainAfterExit=yes`; `active (exited)` is expected. It does not watch later USB disconnects. Retry recovery manually after checking the logs:

```bash
systemctl --user restart ensure-usb-mic.service
pactl get-default-source
pactl list short sources | rg 'usb-ME6'
```

For a longer card wait, run `ENSURE_USB_MIC_WAIT=90 ~/.local/bin/ensure-usb-mic`. Cycling the profile interrupts capture on this card. The script sets the raw mic as default, so reselect an EasyEffects source afterward if that is the intended recording path.

## Live paths and copies

Prefer live paths if these snapshots drift.

| Piece | Live path | Copy |
|---|---|---|
| Recovery script | `~/.local/bin/ensure-usb-mic` | [ensure-usb-mic](ensure-usb-mic) |
| Login unit | `~/.config/systemd/user/ensure-usb-mic.service` | [ensure-usb-mic.service](ensure-usb-mic.service) |

The script is an exact snapshot. The unit replaces this machine's home directory with systemd's `%h` specifier in `Documentation` and `ExecStart`.

## Related

- [TURZX USB stability](../TURZX-SCREEN/usb-stability/) covers the hub shared with audio and later USB re-enumeration.
