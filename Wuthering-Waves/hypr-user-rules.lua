-- Excerpt from ~/.config/caelestia/hypr-user.lua, checked 2026-10-08.
hl.window_rule({
    name = "wuwa-launcher",
    match = { class = "steam_app_default", title = "^Wuthering Waves$" },
    float = true,
    center = true,
    pin = true,
    monitor = "DP-3",
    opacity = "1.0 override 1.0 override",
})
hl.window_rule({
    name = "wuwa-launcher-exe",
    match = { class = "^launcher_main\\.exe$" },
    float = true,
    center = true,
    pin = true,
    monitor = "DP-3",
    opacity = "1.0 override 1.0 override",
})
