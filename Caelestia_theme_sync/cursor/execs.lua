local vars = require("variables")
local fn   = require("utils.functions")

hl.on("hyprland.start", function()
    hl.exec_cmd("hyprpm reload -n")

    -- Keyring, NetworkManager, and auth
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    hl.exec_cmd("/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1")
    -- nm-applet off: the shell bar already shows network status and asks for Wi-Fi passwords
    -- hl.exec_cmd("nm-applet --indicator")

    -- Clipboard history
    hl.exec_cmd("wl-paste --type text --watch ~/.local/bin/cliphist-store-guard")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- Auto delete trash 30 days old
    hl.exec_cmd("trash-empty 30")

    -- Cursors
    hl.exec_cmd("hyprctl setcursor " .. vars.cursorTheme .. " " .. vars.cursorSize)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme " .. vars.cursorTheme)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-size " .. vars.cursorSize)

    -- Update cursor theme from Caelestia dynamic scheme
    hl.exec_cmd("sleep 2 && ~/.local/bin/caelestia-cursor")

    -- Location provider and night light
    hl.exec_cmd("/usr/lib/geoclue-2.0/demos/agent")
    hl.exec_cmd("sleep 1 && gammastep")

    -- Forward bluetooth media commands to MPRIS
    hl.exec_cmd("mpris-proxy")

    -- Start shell
    hl.exec_cmd("caelestia shell -d")

    -- Start EasyEffects
    hl.exec_cmd("easyeffects")

    -- Start KDEConnect
    hl.exec_cmd("kdeconnect-app")

    -- Kainos Talk, while its Start at login is on (~/.config/autostart/kainos-talk.desktop).
    -- This session doesn't start xdg-desktop-autostart.target, so only its generated unit is started.
    hl.exec_cmd("systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY DISPLAY && systemctl --user start 'app-kainos\\x2dtalk@autostart.service'")

    -- Start Steam 3 min after login: its startup file check saturates the SATA SSD
    -- and stretched T3 Code's first launch from ~1s to ~30s (2026-11-11).
    hl.exec_cmd("sleep 180 && steam")

    -- Keep video windows bright while unfocused, using this Hyprland session.
    hl.exec_cmd("systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY && systemctl --user restart hypr-video-nodim.service")

    -- Helium vertical tabs: left strip on DP-3, right strip on DP-2
    -- Run under systemd (Restart=always, journal logs); restart picks up this session's Hyprland env
    hl.exec_cmd("systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY && systemctl --user restart helium-hypr-layout.service")

end)

-- Resizer listeners
local function apply_resizer_rules(win)
    local float_center = {
        hl.dsp.window.float({ action = "on", window = win }),
        hl.dsp.window.center({ window = win }),
    }
    local pip_actions = fn.move_actions(win) or {}

    -- Bitwarden
    fn.resizer(win, "Bitwarden", 20, 54, float_center, true, "class")                                       -- Native app
    fn.resizer(win, "^Extension: %(Bitwarden Password Manager%) %- Bitwarden", 20, 54, float_center, false) -- Firefox
    fn.resizer(win, "nngceckbapebfimnlniiiahkandclblb", 20, 54, float_center, true, "class")                -- Chromium

    -- Picture in picture
    fn.resizer(win, "Picture[- ]in[- ][Pp]icture", 0, 0, pip_actions, false)
end

hl.on("window.title", apply_resizer_rules)
hl.on("window.open", apply_resizer_rules)

-- Close a special workspace once its last window leaves it.
-- misc.close_special_on_empty only covers closing a window or a move dispatcher;
-- a Super+drag to another monitor left the empty special open over the workspace.
-- The timer lets Hyprland finish the move before the window counts are read.
hl.on("window.move_to_workspace", function()
    hl.timer(function()
        for _, mon in ipairs(hl.get_monitors()) do
            local special = mon.active_special_workspace
            if special and special.windows == 0 then
                mon:set_special_workspace(nil)
            end
        end
    end, { timeout = 50, type = "oneshot" })
end)
