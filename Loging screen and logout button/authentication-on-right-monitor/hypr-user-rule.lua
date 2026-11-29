-- Excerpt from ~/.config/caelestia/hypr-user.lua, checked 2026-10-08.
hl.window_rule({
    name = "authentication-on-hdmi",
    match = { class = "^polkit-gnome-authentication-agent-1$" },
    monitor = "HDMI-A-1",
    float = true,
    center = true,
    pin = true,
    focus_on_activate = true,
})
