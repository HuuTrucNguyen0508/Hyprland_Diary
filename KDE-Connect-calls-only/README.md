# KDE Connect: only pairing requests pop up

Kainos Talk now shows phone notifications on the desktop, so KDE Connect does not need to show them too. Since 2026-11-22 Kainos Talk also rings for calls, so KDE Connect shows a desktop popup only for a pairing request. The folder keeps its old name.

## Fix

KDE Connect sends its popups through KNotification. KNotification reads a per-app override file at `~/.config/kdeconnect.notifyrc`, which takes priority over the shipped `/usr/share/knotifications6/kdeconnect.notifyrc`. Leaving `Action=` empty for an event turns off its popup.

The [`kdeconnect.notifyrc`](kdeconnect.notifyrc) in this folder keeps these events:

| Event | Action |
|---|---|
| `pairingRequest` | Popup (pairing a new device needs it) |

It silences these: calls (`callReceived`) and missed calls (`missedCall`), which Kainos Talk now shows with Answer and Decline and whose Android signal also fires for Messenger and WhatsApp calls with no number, phone notifications (`notification`), low phone battery, ping, text shares, remote lock results, digitizer errors and generic errors.

All KDE Connect plugins stay loaded. Clipboard, file sharing, SMS and telephony still work; only the popups change.

## Apply

```fish
cp kdeconnect.notifyrc ~/.config/kdeconnect.notifyrc
pkill -x kdeconnectd; kdeconnect-cli --refresh   # D-Bus restarts the daemon
kdeconnect-cli -l                                # wait for "paired and reachable"
```

The backup of the previous file (which only set `callReceived` to `Popup|Sound`) is `~/.config/kdeconnect.notifyrc.bak-2026-11-17`. The calls-only version, from before 2026-11-22, is `~/.config/kdeconnect.notifyrc.bak-2026-11-22`.

## Undo

Delete `~/.config/kdeconnect.notifyrc`, or set `Action=Popup` again for each event you want back, then restart `kdeconnectd`.
