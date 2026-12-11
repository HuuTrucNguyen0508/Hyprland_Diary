# Trucserver firewall (Tailscale only)

Start here: this helps if you run a home server on Tailscale and want it reachable from your tailnet devices only, not from whoever else is on the Wi-Fi and not from the internet over IPv6. It is one nftables table in its own namespace, so it doesn't fight the rules Tailscale and Docker write.

- Server: `trucserver`, a laptop running Debian 13 (trixie) with Tailscale 1.106
- Rules: `/etc/tailnet-only.nft`, loaded at boot by `tailnet-only-firewall.service`
- Reach it at: the server's Tailscale IP (`tailscale ip -4` on the server). The LAN IP times out.
- Turn it off: `sudo systemctl disable --now tailnet-only-firewall.service`
- Quick check from the desktop: `timeout 8 bash -c '</dev/tcp/192.168.1.126/22' && echo OPEN || echo BLOCKED` should print `BLOCKED`

## Why it exists

Added 11 December 2026. I wanted the server reachable only from approved Tailscale devices. Before this it had no firewall at all.

Most of its services were already fine. They listen on `127.0.0.1` or on the Tailscale address only (Prometheus node exporter on 9100, Tailscale Serve on 443). SSH was the problem. `sshd` listened on `0.0.0.0:22` and `[::]:22`, which means the Wi-Fi LAN and the machine's public IPv6 address. Whether the internet could actually reach port 22 came down to the router's IPv6 firewall, which is not something I want to depend on.

The desktop was also logging in over the LAN all day. The vault sync timer pushed to `192.168.1.126` every 30 minutes, about 140 logins on the day I checked. So cutting the LAN off in one go would have silently broken that.

## What shipped

A single nftables table, `inet tailnet_only`, with two chains.

Input chain, policy drop. It accepts:

| Rule | Why |
| --- | --- |
| `lo` | local services talking to each other |
| `ct state established,related` | replies to connections the server started (apt, GitHub, adb, wake-on-LAN) |
| `iifname "tailscale0"` | everything from the tailnet. Tailscale ACLs decide which peers get this far. |
| `udp dport 41641` | Tailscale's direct WireGuard path. Without it peers fall back to DERP relays. |
| `docker0`, `br-*` | containers talking to the host |
| DHCP replies, IPv6 neighbour discovery | so the machine keeps its LAN address and IPv6 works |

Everything else hits `counter drop comment "non-tailscale inbound"`. Ping from the LAN gets no reply any more.

Forward chain, policy accept, but anything that isn't established, from `tailscale0`, or from a Docker bridge is dropped. That covers the trap where a container publishes a port on `0.0.0.0` and Docker's own iptables rules let the LAN straight in.

Both chains run at priority `filter - 10`, before Docker's and Tailscale's own filter rules. A packet has to pass every hook, so this table can block but never accidentally allow something those rules drop.

The file starts with `table inet tailnet_only` then `delete table inet tailnet_only`. That makes reloading idempotent: running `nft -f` twice replaces the table rather than stacking duplicate rules.

### Boot order

`tailnet-only-firewall.service` is a oneshot with `DefaultDependencies=no`, ordered `Before=network-pre.target` and wanted by `sysinit.target`. The rules are in place before any interface comes up. If the file fails to load, the unit fails and the machine boots with no firewall, which is the old state. I picked that over the alternative (a policy-drop table with no tailnet rule), because a lockout means walking over to the laptop.

### Moving the desktop off the LAN

The change went in two steps.

1. The first version kept one exception: `ip saddr 192.168.1.129 tcp dport 22 accept comment "desktop-lan-ssh-temp"`, the desktop's LAN IP. A rollback timer was armed while the rules went live, then cancelled once a test from the phone passed.
2. On the desktop, `Host trucserver` in `~/.ssh/config` moved from the LAN IP to the server's Tailscale IP. Every job that talks to the server goes through that alias (the vault sync, a music sync, an SSH tunnel), so one line moved all of them. After that, the exception line was deleted and the firewall reloaded.

Before switching the alias, I checked the server shows the same host keys on its Tailscale IP as on the LAN IP, then copied the `known_hosts` entries over under the new address:

```bash
ssh-keyscan -t ed25519,ecdsa,rsa <tailscale-ip> 2>/dev/null | grep -v '^#' | awk '{print $2,$3}' | sort > /tmp/a
grep '^192.168.1.126 ' ~/.ssh/known_hosts | awk '{print $2,$3}' | sort > /tmp/b
diff /tmp/a /tmp/b && echo KEYS_MATCH
grep '^192.168.1.126 ' ~/.ssh/known_hosts | sed 's/^192\.168\.1\.126 /<tailscale-ip> /' >> ~/.ssh/known_hosts
```

The alias uses the IP and not the MagicDNS name because the desktop's `tailscale status` health check warns that systemd-resolved and NetworkManager aren't wired together, so MagicDNS may not resolve there.

## Who counts as approved

This firewall trusts the whole `tailscale0` interface. The tailnet still has the default allow-all ACL, so every device on it can reach every port, including devices shared in by a second user. That was a deliberate call at the time. Narrowing it is a Tailscale ACL change in the admin console, not an nftables one.

## Checks

From the server:

```bash
systemctl is-active tailnet-only-firewall.service       # active
sudo nft list chain inet tailnet_only input              # rules plus the drop counter
sudo nft -c -f /etc/tailnet-only.nft                     # syntax check before a reload
```

From another LAN device (the phone over Wi-Fi was the test the first time):

```bash
nc -vz -w 5 192.168.1.126 22          # times out
nc -vz -w 5 <tailscale-ip> 22         # succeeds
```

The drop counter going up while you poke the LAN IP is the easiest sign the rule is doing the work.

## Commands

```bash
sudo systemctl restart tailnet-only-firewall.service       # reload after editing the file
sudo systemctl disable --now tailnet-only-firewall.service # turn it off (ExecStop deletes the table)
sudo systemctl enable --now tailnet-only-firewall.service  # turn it back on
```

To let one more LAN host in for a while, add a line above the final drop and restart the unit:

```
ip saddr 192.168.1.X tcp dport 22 accept comment "why-and-until-when"
```

## Live paths

Prefer the live paths if the copies here drift.

| Piece | Where | Path |
| --- | --- | --- |
| Rules | server | `/etc/tailnet-only.nft` |
| Boot unit | server | `/etc/systemd/system/tailnet-only-firewall.service` |
| SSH alias | desktop | `~/.ssh/config`, `Host trucserver` |
| Pre-change backups | desktop | `~/.ssh/config.bak-lan`, `~/.ssh/known_hosts.bak-lan` |
| Pre-change backup | server | `/etc/tailnet-only.nft.bak-2026-12-11` (still has the temporary exception) |

## Copies in this folder

| File | What it is |
| --- | --- |
| `tailnet-only.nft` | the rules as loaded now, without the temporary exception |
| `tailnet-only-firewall.service` | the systemd unit that loads them at boot |
| `ssh-config-trucserver` | the desktop's SSH alias, Tailscale IP replaced with `100.x.y.z` |

## Related

- [Snapshots and recovery](../Snapshots-and-recovery/): the desktop's own rollback setup
