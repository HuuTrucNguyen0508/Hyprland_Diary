-- Separate excerpts from ~/.config/hypr/hyprland/rules.lua, checked 2026-10-08.
-- Uses editor_app_tag and helpers defined elsewhere in that file.
tagged_rule(editor_app_tag, {
    "com.t3tools.T3Code" -- T3 Code (special:editor / Super+C)
}, "class")

create_tag(editor_app_tag, { workspace = "special:editor" })
