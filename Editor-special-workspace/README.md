# Super+C editor workspace

## Start here

This keeps the desktop coding app on Hyprland's `special:editor` workspace and toggles it with Super+C. The current configuration opens T3 Code; the earlier setup opened Orca. Checked on 8 October 2026.

The shortcut uses Caelestia's shared `fn.toggle("editor")` helper, the same mechanism used for music and system-monitor workspaces. The default helper still knows about Orca, but `~/.config/caelestia/cli.json` disables that entry and enables T3 Code with `gtk-launch t3code-fork`. Window rules match `com.t3tools.T3Code` and put it on `special:editor`.

## Checks and reload

```bash
rg -n 'kbEditor|fn.toggle\("editor"\)' ~/.config/hypr/variables.lua ~/.config/hypr/hyprland/keybinds.lua
jq '.toggles.editor' ~/.config/caelestia/cli.json
hyprctl -j clients | jq '.[] | select(.class == "com.t3tools.T3Code") | {class, title, workspace}'
test -f ~/.local/share/applications/t3code-fork.desktop
```

Press Super+C to open or hide the workspace. If the app is absent, the enabled toggle entry supplies its launch command. `gtk-launch` resolves the local desktop file; the command should match that file's installed name.

After changing live binds or rules, run `hyprctl reload`. This entry records the existing configuration; the update did not exercise the shortcut or reload the session.

## Live paths and copies

Prefer live paths if copies drift. These are small excerpts, not replacements for the complete files.

| Piece | Live path | Copy |
|---|---|---|
| Shortcut name and bind | `~/.config/hypr/variables.lua`, `~/.config/hypr/hyprland/keybinds.lua` | [keybinds-excerpt.lua](keybinds-excerpt.lua) |
| Enabled app and command | `~/.config/caelestia/cli.json` | [cli-editor-excerpt.json](cli-editor-excerpt.json) |
| Editor window tag and workspace | `~/.config/hypr/hyprland/rules.lua` | [rules-excerpt.lua](rules-excerpt.lua) |
| Shared toggle implementation | `~/.config/hypr/utils/functions.lua` | Live source only |
| T3 Code desktop entry | `~/.local/share/applications/t3code-fork.desktop` | Live source only |

## Related

- [Orca/Cursor terminal theme](../Orca-ide-theme-error/) records the separate Fish OSC colour problem.
- [Caelestia launcher](../Caelestia-launcher-flow/) records Super search; Super+C uses the editor workspace toggle.
