-- Administrative password dialogs belong on the right display (ASUS), on every workspace.
hl.window_rule({
    name = "authentication-on-right",
    match = { class = "^polkit-gnome-authentication-agent-1$" },
    monitor = "desc:ASUSTek COMPUTER INC VG27WQ S6LMDW006081",
    float = true,
    center = true,
    pin = true,
    focus_on_activate = true,
})
