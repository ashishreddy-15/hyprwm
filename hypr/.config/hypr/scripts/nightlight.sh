#!/usr/bin/env bash
# Night light switch on top of hyprsunset (its schedule: ~/.config/hypr/hyprsunset.conf).
#
#   nightlight.sh toggle   flip warm (4500 K) / day (no filter) now (Super+N, Quick settings)
#   nightlight.sh state    prints "warm" or "day" (Quick settings)
#
# The flip lasts until hyprsunset's next scheduled switch (07:00 or 17:30),
# which sets the profile again. State is read from hyprsunset over IPC:
# `identity get` (read only; plain `identity` would switch the filter off).
set -euo pipefail

WARM_K=4500

die() { echo "nightlight.sh: $*" >&2; exit 1; }

# warm | day; fails when hyprsunset isn't answering
current() {
    local id
    id=$(hyprctl hyprsunset identity get 2>/dev/null) || return 1
    case $id in
        false) echo warm ;;
        true)  echo day ;;
        *)     return 1 ;;
    esac
}

notify() {
    notify-send -a nightlight -u low -t 1500 -h string:x-dunst-stack-tag:nightlight "Night light" "$1" || true
}

case ${1:-} in
    state)
        current || echo day ;;
    toggle)
        now=$(current) || die "hyprsunset isn't running"
        if [[ $now == warm ]]; then
            hyprctl hyprsunset identity true >/dev/null
            notify "off"
        else
            hyprctl hyprsunset temperature "$WARM_K" >/dev/null
            notify "on (${WARM_K}K)"
        fi ;;
    *) die "usage: toggle | state" ;;
esac
