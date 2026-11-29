-- Helium vertical tabs: left strip on the AW (DP-3), right strip on the ASUS (DP-2)
-- Run under systemd (Restart=always, journal logs); restart picks up this session's Hyprland env
hl.exec_cmd("systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY && systemctl --user restart helium-hypr-layout.service")
