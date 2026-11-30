-- ── Autostart ────────────────────────────────────────────────
-- Only this session's helpers.
--
-- Quickshell starts first: it owns org.freedesktop.Notifications, so a
-- notification sent early can't D-Bus-activate dunst in this session.

local scripts = os.getenv("HOME") .. "/.config/hypr/scripts/"

hl.on("hyprland.start", function()
    -- Wallpaper: swaybg draws it once into a plain buffer per screen (~30 MB).
    -- Quickshell drew it as GPU surfaces before, which held ~185 MB (measured).
    -- "*" covers screens plugged in later too.
    hl.exec_cmd("swaybg -o '*' -i " .. os.getenv("HOME") .. "/.config/hypr/wallpaper.jpg -m fill -c '#13160f'")

    -- bar, launcher, notifications, OSDs, battery warnings: kept running for
    -- this session only, and restarted after a crash (scripts/qs-loop.sh)
    hl.exec_cmd(scripts .. "qs-loop.sh")

    -- Share the session env with D-Bus/systemd, then start hyprland-session.target.
    -- It brings up graphical-session.target, which xdg-desktop-portal requires
    -- (file pickers, screen sharing).
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP HYPRLAND_INSTANCE_SIGNATURE"
        .. " && systemctl --user start hyprland-session.target")
    -- polkit: Quickshell is the agent (Polkit.qml); it starts hyprpolkitagent
    -- itself if it can't register

    -- Night light: hyprsunset switches warm / day on its own schedule
    -- (hyprsunset.conf); Super+N flips it until the next switch (scripts/nightlight.sh)
    hl.exec_cmd("hyprsunset")

    -- Idle: lock 5 min, screens off 10 min, suspend on battery 15 min
    hl.exec_cmd(scripts .. "keep-awake.sh start")

    -- Clipboard history (entries marked sensitive by password managers are skipped)
    hl.exec_cmd("wl-paste --watch cliphist -max-items 200 store")
    hl.exec_cmd("wl-paste --type image --watch cliphist -max-items 200 store")
end)

-- Stop the session target on exit, so the next login starts clean
hl.on("hyprland.shutdown", function()
    hl.exec_cmd("systemctl --user stop hyprland-session.target")
end)
