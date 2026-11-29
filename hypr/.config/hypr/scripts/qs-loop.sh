#!/bin/sh
# Keeps Quickshell running for this Hyprland session, and only this one.
#   started by autostart.lua at login, and again by qs-restart.sh
# Restarts Quickshell after a crash (it once segfaulted in QWindow::setScreen
# during a config reload); a clean exit (status 0) ends the loop.
# Stops once the Hyprland that started it has exited: Hyprland removes its
# hyprland.lock then. Without this, a loop that qs-restart.sh had detached
# outlived a logout and started a second Quickshell (a second bar) on the
# next login.
lock="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/hypr/${HYPRLAND_INSTANCE_SIGNATURE:-none}/hyprland.lock"
# At login Hyprland runs autostart.lua a moment before it writes the lock:
# wait for it (up to 10 s), or the loop would end before starting anything.
tries=0
while [ ! -e "$lock" ] && [ "$tries" -lt 20 ]; do
    sleep 0.5
    tries=$((tries + 1))
done
while [ -e "$lock" ]; do
    qs && exit 0
    sleep 1
done
