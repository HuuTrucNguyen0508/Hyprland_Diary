# Home stats app

## Start here

Use this app to check a home server and a gaming PC from a phone over Tailscale. Both machines share a Green Cell UPS, read by the server over USB (see [Shared UPS](../Shared-UPS/)).

1. Connect the phone to Tailscale.
2. Open [Home stats](https://trucserver.taila3d69a.ts.net:8443/) in Chrome.
3. Choose **Install app** in the menu. Some versions put it under **Add to Home screen**.

On a desktop, open the same address in Helium or Brave and choose **Install** in the address bar or browser menu. The plain [HTTP page](http://100.100.80.93:9101/) still works for browsing. Use HTTPS for installation and offline startup.

## Android app

The native **Home stats** app lives in `~/Documents/Code/Home-Stats-App` on the desktop. It opens the same dashboard in Android WebView. Unlike Chrome's **Install app**, it sizes the page to the space between the system bars and paints the gesture area with the page background. Long-press the icon for **Server** and **Main PC** shortcuts.

If the page fails to load over HTTPS, the app tries `http://100.100.80.93:9101/` once. Both addresses need Tailscale. If both fail, tap **Retry** or reconnect to the network.

Build and install the debug APK on the POCO F7 Ultra with wireless ADB connected.

```sh
cd "$HOME/Documents/Code/Home-Stats-App"
export JAVA_HOME="$HOME/.jdks/temurin-17"
export ANDROID_HOME="$HOME/Android/Sdk"
./gradlew assembleDebug
"$ANDROID_HOME/platform-tools/adb" -s 100.115.143.49:5555 install -r app/build/outputs/apk/debug/app-debug.apk
```

## What the tabs show

The December 2026 update moved the PC controls into their own tab. The tabs sit at the bottom on phones and at the top on wider screens. Opening the app restores your last tab when browser storage is available. A bookmarked tab takes priority.

| View | What to look for |
|---|---|
| [Server](https://trucserver.taila3d69a.ts.net:8443/#server) | Live stats, events, alerts, temperature history, processes, disks, network and services. Email links open this tab. |
| [Main PC](https://trucserver.taila3d69a.ts.net:8443/#pc) | Wake, sleep, shut down, backup status and desktop stats. Tap a metric for a 15-minute or one-hour chart. The temperature chart includes both CPU and GPU. |
| Shared UPS | Battery, estimated runtime, combined load, input voltage and last cut. The server reads NUT every 5 seconds. Readings disappear after 45 seconds without one or after two failed reads in a row. |

The desktop posts every five seconds and scans processes every 15 seconds. The GPU reader keeps one `nvidia-smi` process running. The network total counts physical devices only. Tailscale appears separately in the interface list. The disk list shows one mount per local device.

After 20 seconds without a sample, PC charts disappear and the header shows the last sample time. The controls remain available while the server is reachable. The server holds up to 720 chart rows in memory. Restarting it clears PC history. PC measurements generate no warnings, events, emails or disk logs. Existing backup and power alerts still run.

The service worker caches the page, manifest and icons. It always fetches API data from the network. If the server is unreachable, the app hides readings and controls and retries. Change the cache version in `sw.js` when updating the page.

## Live paths and copies

Prefer the live paths if these copies drift. The server files live under `~/.local/share/server-stats/` on trucserver.

| Copy here | Live path or purpose |
|---|---|
| `index.html` | Server page, styles and JavaScript |
| `statsd.patch` | Changes to the server's `statsd.py` against the December 14 backup. Apply once with `patch -p1 < statsd.patch` in a copy of that directory. |
| `manifest.webmanifest`, `sw.js` | App shortcuts, install settings and offline startup |
| `icon-192.png`, `icon-512.png`, `maskable.png`, `apple-touch-icon.png` | Install icons based on the original favicon |
| `pc-stats-push` | Desktop script in `~/.local/bin/` |
| `pc-stats-push.service` | Desktop unit in `~/.config/systemd/user/` |
| `../Shared-UPS/ups.py` | Server-side UPS reader and power events |

## Check or restart

On the desktop, check the stats sender and the command listener. A fresh sample should include 24 CPU threads on this PC.

```sh
systemctl --user status pc-stats-push pc-remote-agent
systemctl --user restart pc-stats-push
curl -fsS http://100.100.80.93:9101/api/pc/stats | jq '[.fresh, (.now.threads | length)]'
curl -fsS https://trucserver.taila3d69a.ts.net:8443/api/pc | jq '{awake, agent, ups}'
```

On trucserver, keep the desktop agents on direct HTTP over Tailscale. The server checks the TCP peer for PC uploads and command polling. Proxied requests cannot act as the PC.

```sh
systemctl --user restart server-stats
curl -fsS http://100.100.80.93:9101/healthz
tailscale serve status
# Restore only the stats mapping if missing
tailscale serve --bg --https=8443 http://100.100.80.93:9101
```

## Roll back

On the desktop, run `systemctl --user disable --now pc-stats-push`. Leave `pc-remote-agent` running.

On trucserver, restore the changed files without replacing logs, the mail queue or events. Remove only port 8443. T3 Code uses the default HTTPS port.

```sh
cd ~/.local/share/server-stats
cp -p ../server-stats-backups/2026-12-14/{index.html,statsd.py,ups.py} .
systemctl --user restart server-stats
curl -fsS http://100.100.80.93:9101/healthz
tailscale serve --https=8443 off
tailscale serve status
```

After rollback, use the HTTP page and remove the installed app or clear site data for port 8443 to discard the cached page.

## Related

- [Main PC controls and backup](../Main-PC-card/)
- [Shared UPS](../Shared-UPS/)
- [Tailnet firewall](../Trucserver-firewall/)
