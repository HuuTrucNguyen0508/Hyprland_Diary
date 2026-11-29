-- Separate excerpts, checked 2026-10-08. Not a complete Lua config.
-- ~/.config/hypr/variables.lua, inside its variables table:
    kbEditor                   = "SUPER + C",

-- ~/.config/hypr/hyprland/keybinds.lua:
create_bind(vars.kbEditor, fn.toggle("editor"))
