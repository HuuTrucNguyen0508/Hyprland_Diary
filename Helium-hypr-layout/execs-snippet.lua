-- Helium vertical tabs: left strip on DP-2, right strip on DP-3
-- Run under systemd (Restart=always, journal logs); restart picks up this session's Hyprland env
hl.exec_cmd("systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY && systemctl --user restart helium-hypr-layout.service")
