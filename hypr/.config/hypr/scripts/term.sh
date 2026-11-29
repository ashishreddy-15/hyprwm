#!/bin/sh
# Opens a terminal: a window on the foot server (footclient), or plain foot
# when the server's socket isn't there. Takes footclient/foot options:
#   term.sh                       a shell
#   term.sh -a dropdown           with an app id (the drop-down terminal)
#   term.sh --hold -- CMD ARGS    run CMD, keep the window open after it
# The fallback depends only on the socket: footclient's exit status is the
# shell's, so `footclient || foot` opened a second terminal whenever a
# window was closed.
#
# On the external monitor the font is smaller: it has ~108 pixels per inch
# against the laptop's ~162, so the same size looks half as big again there.
# A window moved to the other screen keeps its size. The laptop's size is
# foot.ini's (11.5).
EXTERNAL_FONT="Maple Mono NF:size=10"

dir=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}

# the focused monitor; an external one gets EXTERNAL_FONT
monitor=$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.monitor // empty' 2>/dev/null)
case $monitor in
    ""|eDP*) ;;
    *) set -- -o "font=$EXTERNAL_FONT" "$@" ;;
esac

# foot.sock is foot-server.socket's, and systemd leaves the file behind when
# the unit stops, so check the unit too. foot-<display>.sock is a server
# started by hand (`foot --server`), which removes its socket on exit.
if [ -S "$dir/foot-${WAYLAND_DISPLAY:-}.sock" ] ||
   { [ -S "$dir/foot.sock" ] && systemctl --user --quiet is-active foot-server.socket; }; then
    exec footclient -E "$@"     # -E: the shell gets this session's environment
fi
exec foot "$@"
