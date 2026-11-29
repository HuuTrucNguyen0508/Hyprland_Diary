# Administrative password dialogs on the right monitor

## Start here

This places Polkit administrative password dialogs on `HDMI-A-1`, the right 1080p monitor in this Hyprland session. The rule floats and centers the dialog, pins it across workspaces, and lets it receive focus when activated. Checked against the live configuration on 8 October 2026.

The rule matches `polkit-gnome-authentication-agent-1`. It affects this desktop authentication agent; it does not move a terminal's `sudo` prompt or the SDDM login screen.

```bash
rg -n -A 9 'authentication-on-hdmi' ~/.config/caelestia/hypr-user.lua
hyprctl -j monitors | jq '.[] | {name, x, y, width, height}'
hyprctl -j clients | jq '.[] | select(.class == "polkit-gnome-authentication-agent-1") | {class, monitor, floating, pinned, at, size}'
```

For an authorized privileged operation that needs authentication, use `pkexec` with the exact command. A harmless placement check is `pkexec /usr/bin/true`; a cached authorization may complete without showing a dialog.

## Live path and copy

Prefer `~/.config/caelestia/hypr-user.lua` if the copy drifts. [hypr-user-rule.lua](hypr-user-rule.lua) contains only the `authentication-on-hdmi` rule, copied verbatim. It is an excerpt, not a replacement for the whole user configuration.

After editing the live rule, reload with `hyprctl reload`. Reopen a prompt to check its placement. No reload or authentication test was run for this documentation update.

## Related

- [Login screen monitor mismatch](../login-screen-monitor-mismatch/) covers SDDM before login, with its separate KWin monitor configuration.
- [Logout button](../logout-button/) covers returning to that greeter.
