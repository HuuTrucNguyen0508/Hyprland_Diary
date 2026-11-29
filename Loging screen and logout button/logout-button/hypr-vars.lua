local vars = {
    terminal                   = "ghostty",
    browser                    = "helium",
    editor                     = "gtk-launch t3code-fork",
    fileExplorer               = "dolphin",
    sleepGestureCmd            = "systemctl suspend",
}

-- Folio desktop environment overrides; empty unless `caelestia-desktop-env folio` is active.
for k, v in pairs(require("folio-de").vars()) do
    vars[k] = v
end

return vars
