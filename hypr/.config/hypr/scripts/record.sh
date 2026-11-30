#!/usr/bin/env bash
# Toggle screen recording of a selected area (wf-recorder). Bound to Shift+Print.
# First press: pick an area with slurp and start. Second press: stop and save.
# The bar shows REC in amber while wf-recorder runs: this script tells it
# (`qs ipc call status refresh`) once wf-recorder is up and again when it ends,
# whether stopped by the second press or exiting on its own.
DIR="${XDG_VIDEOS_DIR:-$HOME/Videos}/recordings"
STATE="${XDG_RUNTIME_DIR:-/tmp}/recording.path"

refresh() { timeout 2 qs ipc call status refresh >/dev/null 2>&1 || true; }

notify() {
    notify-send -a recording -u low -t 3000 \
        -h string:x-dunst-stack-tag:recording "Screen recording" "$1"
}

if pgrep -x wf-recorder >/dev/null; then
    pkill -INT -x wf-recorder
    notify "saved: $(cat "$STATE" 2>/dev/null)"
    exit 0
fi

command -v wf-recorder >/dev/null || { notify "wf-recorder is not installed"; exit 1; }

area=$(slurp -d -b 0f110d99 -c db892d -s 00000000 -w 1) || exit 0   # Escape cancels
mkdir -p "$DIR"
file="$DIR/rec-$(date +%Y%m%d-%H%M%S).mp4"
echo "$file" > "$STATE"
notify "recording... press Shift+Print to stop"

# REC on: a helper waits (up to 3 s) for wf-recorder to appear, then tells the bar
( for _ in {1..30}; do pgrep -x wf-recorder >/dev/null && break; sleep 0.1; done; refresh ) &

# wf-recorder runs in the foreground, not as a background job: bash makes
# background jobs of a script ignore SIGINT, and the second press stops it with
# `pkill -INT -x wf-recorder` (sent to wf-recorder only, not to this script),
# which lets it finish writing the mp4. When it exits, REC off.
wf-recorder -g "$area" -f "$file"
refresh
