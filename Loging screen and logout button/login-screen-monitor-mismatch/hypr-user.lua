-- Alienware AW3426DW: main screen, left.
hl.monitor({
    output = "desc:Dell Inc. AW3426DW H16NYH4",
    disabled = false,
    mode = "3440x1440@279.96Hz",
    position = "0x0",
    scale = 1,
    vrr = 3, -- G-Sync for fullscreen games only (content = "game" rule in hypr-user.lua); ASUS stays off via misc.vrr = 0
    bitdepth = 10,
    cm = "srgb",
    sdrbrightness = 2.5,
    sdrsaturation = 1.2,
    sdr_min_luminance = 0, -- SDR black = 0 nits in HDR (default 0.2 lifts OLED blacks to grey)
})

-- ASUS VG27WQ, right of the AW, landscape (physically turned back from portrait
-- on 2026-11-29). For portrait again: transform = 3 (or 1 if upside down) and
-- position = "3440x-560" to centre its 2560 px height on the AW's 1440.
hl.monitor({
    output = "desc:ASUSTek COMPUTER INC VG27WQ S6LMDW006081",
    disabled = false,
    mode = "2560x1440@120.00Hz",
    position = "3440x0",
    scale = 1,
    transform = 0,
    bitdepth = 10,
    cm = "srgb",
})
