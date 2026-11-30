#!/usr/bin/env bash
# Backend for Quick settings (QuickSettings.qml, Super+A). Read only when the
# panel opens, so nothing polls while it's closed.
#
#   quick.sh state                     JSON: Wi-Fi, Bluetooth, night light,
#                                      laptop brightness
#   quick.sh monitor                   JSON: external monitor brightness over
#                                      DDC ({} when there's none)
#   quick.sh wifi on|off
#   quick.sh bluetooth on|off
#   quick.sh brightness laptop|monitor PERCENT
set -uo pipefail

die() { echo "quick.sh: $*" >&2; exit 1; }
here=$(dirname "$(realpath "$0")")

state() {
    local wifi=false name="" bt=false blocked=false devices=0 device="" night=day laptop=null
    [[ $(nmcli -t radio wifi 2>/dev/null) == enabled ]] && wifi=true
    name=$(nmcli -t -f TYPE,STATE,CONNECTION device 2>/dev/null \
        | awk -F: '$1 == "wifi" && $2 == "connected" { sub(/^[^:]*:[^:]*:/, ""); print; exit }')
    if rfkill -nr -o TYPE,SOFT,HARD 2>/dev/null | awk '$1 == "bluetooth" && ($2 == "blocked" || $3 == "blocked")' | grep -q .; then
        blocked=true
    fi
    if timeout 2 bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then
        bt=true
        mapfile -t connected < <(timeout 2 bluetoothctl devices Connected 2>/dev/null | cut -d' ' -f3-)
        devices=${#connected[@]}
        device=${connected[0]:-}
    fi
    [[ $("$here/nightlight.sh" state 2>/dev/null) == warm ]] && night=warm
    if pct=$(brightnessctl -c backlight -m 2>/dev/null | cut -d, -f4 | tr -d '%') && [[ $pct =~ ^[0-9]+$ ]]; then
        laptop=$pct
    fi
    jq -nc --argjson wifi "$wifi" --arg name "$name" --argjson bt "$bt" --argjson blocked "$blocked" \
        --argjson devices "$devices" --arg device "$device" --arg night "$night" --argjson laptop "$laptop" \
        '{wifi: $wifi, wifiName: $name, bluetooth: $bt, btBlocked: $blocked, btDevices: $devices,
          btDevice: $device, nightLight: ($night == "warm"), laptop: $laptop}'
}

monitor() {
    # --brief prints: VCP 10 C <current> <max>
    local out
    out=$(timeout 4 ddcutil getvcp 10 --brief 2>/dev/null) || { echo '{}'; return; }
    read -r _ _ _ cur max <<<"$out"
    if [[ $cur =~ ^[0-9]+$ && $max =~ ^[0-9]+$ ]] && (( max > 0 )); then
        jq -nc --argjson pct "$(( cur * 100 / max ))" '{monitor: $pct}'
    else
        echo '{}'
    fi
}

percent() { if ! [[ ${1:-} =~ ^[0-9]{1,3}$ ]] || (( $1 > 100 )); then die "percent is 0-100"; fi; }

case ${1:-} in
    state)   state ;;
    monitor) monitor ;;
    wifi)
        [[ ${2:-} == on || ${2:-} == off ]] || die "wifi on|off"
        nmcli radio wifi "$2" ;;
    bluetooth)
        case ${2:-} in
            on)  rfkill unblock bluetooth 2>/dev/null; sleep 0.3; timeout 5 bluetoothctl power on >/dev/null ;;
            off) timeout 5 bluetoothctl power off >/dev/null ;;
            *)   die "bluetooth on|off" ;;
        esac ;;
    brightness)
        percent "${3:-}"
        case ${2:-} in
            laptop)  brightnessctl -q -c backlight set "$(( $3 < 1 ? 1 : $3 ))%" ;;   # never fully dark
            monitor) ddcutil setvcp 10 "$3" --noverify >/dev/null ;;
            *)       die "brightness laptop|monitor PERCENT" ;;
        esac ;;
    *) die "usage: state | monitor | wifi on|off | bluetooth on|off | brightness laptop|monitor PERCENT" ;;
esac
