-- Mark game windows as game content so the AW's vrr = 3 (fullscreen games
-- only) engages for them and not for fullscreen Helium or video. Applies when
-- a window opens, so a game already running needs a restart.
hl.window_rule({
    name = "vrr-game-content",
    match = { class = "^(steam_app_[0-9]+|steam_app_default|gamescope)$" },
    content = "game",
})

-- Kuro launcher under Proton reports steam_app_default / "Wuthering Waves".
-- Wine repositions after map; one-shot center loses. Lutris prelaunch
-- ~/.local/bin/wuwa-launcher-keep-on-screen re-centers while it drifts.
hl.window_rule({
    name = "wuwa-launcher",
    match = { class = "steam_app_default", title = "^Wuthering Waves$" },
    float = true,
    center = true,
    pin = true,
    monitor = "desc:Dell Inc. AW3426DW H16NYH4",
    opacity = "1.0 override 1.0 override",
})
hl.window_rule({
    name = "wuwa-launcher-exe",
    match = { class = "^launcher_main\\.exe$" },
    float = true,
    center = true,
    pin = true,
    monitor = "desc:Dell Inc. AW3426DW H16NYH4",
    opacity = "1.0 override 1.0 override",
})
