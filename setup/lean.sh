#!/usr/bin/env bash
# Lower resource use: turn off system services this laptop doesn't use, and
# tune the kernel and Wi-Fi for idle power. Taken from ~/Projects/dotfiles,
# keeping only what is safe here.
#
#   services   each one is turned off only if a check shows it is unused
#              (no Stratis pools, no homed users, no modem, no cron or at
#              jobs, journald keeping logs on disk, ...)
#   alsa       the resident alsactl daemon -> Fedora's one-shot restore
#   sysctl     setup/lean/90-horizon-lean.conf        -> /etc/sysctl.d/
#   wi-fi      setup/lean/90-horizon-wifi-powersave.conf -> /etc/NetworkManager/conf.d/
#   power      tuned + tuned-ppd (two Python daemons, ~42 MB) -> power-profiles-
#              daemon (~4 MB). Same D-Bus interface, so the bar and Quick
#              settings work as before; the current power mode is kept.
#
# Left on on purpose: dnf-makecache.timer (the bar's update count reads its
# cache), kmscon on the text consoles (the recovery path in the README),
# plocate's daily index (`locate`).
#
# Usage: setup/lean.sh [--dry-run] [--undo]
#   --dry-run   show what would change (no sudo needed)
#   (none)      apply (asks for sudo); takes effect at once, no reboot
#   --undo      turn back on exactly what this script turned off, and
#               remove its files
#
# What it changed is recorded in /var/lib/horizon-lean/, so --undo never
# touches a service you turned off yourself. Safe to run again.
set -Eeuo pipefail
# never stop without saying where
trap 'echo "error: setup/lean.sh line $LINENO: $BASH_COMMAND (exit $?)" >&2' ERR

DRY=0 UNDO=0
for a in "$@"; do
    case $a in
        --dry-run) DRY=1 ;;
        --undo)    UNDO=1 ;;
        -h|--help) sed -n '2,/^set -euo/{/^#/s/^# \{0,1\}//p}' "$0"; exit 0 ;;
        *) echo "unknown option: $a (see --help)" >&2; exit 2 ;;
    esac
done

HERE="$(dirname "$(realpath "$0")")"
STATE=/var/lib/horizon-lean
SYSCTL=/etc/sysctl.d/90-horizon-lean.conf
NMCONF=/etc/NetworkManager/conf.d/90-horizon-wifi-powersave.conf
ALSA=/etc/alsa/state-daemon.conf
PPD=(net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile)

# root through doas once setup/doas.sh has set it up, else sudo
if command -v doas >/dev/null && [[ -e /etc/doas.conf ]]; then AS_ROOT=doas; else AS_ROOT=sudo; fi
if (( ! DRY )) && (( EUID != 0 )); then exec "$AS_ROOT" "$0" "$@"; fi

run()  { if (( DRY )); then printf '    [dry-run] %s\n' "$*"; else "$@"; fi; }
ok()   { printf '    ✓ %s\n' "$*"; }
skip() { printf '    - %s\n' "$*"; }
did()  { printf '    + %s\n' "$*"; }
warn() { printf '    ! %s\n' "$*" >&2; FAILED=1; }
FAILED=0

# the power mode now (power-saver, balanced, performance), or nothing
active_profile() { busctl get-property "${PPD[@]}" 2>/dev/null | sed -n 's/^s "\(.*\)"$/\1/p'; }
# set it once the daemon is on the bus (it takes a moment after starting)
set_profile() {
    [[ -n ${1:-} ]] || return 0
    if (( DRY )); then printf '    [dry-run] power mode -> %s\n' "$1"; return 0; fi
    local _
    for _ in $(seq 20); do
        busctl set-property "${PPD[@]}" s "$1" 2>/dev/null && return 0
        sleep 0.25
    done
    warn "couldn't set the power mode back to $1; pick it in Quick settings"
}

# ── undo ──
if (( UNDO )); then
    echo "==> Turning back on what setup/lean.sh turned off"
    if [[ -f $STATE/services ]]; then
        # masked ones first: a masked unit can't be enabled
        mapfile -t lines <"$STATE/services"
        for line in "${lines[@]}"; do
            [[ $line == mask:* ]] && { run systemctl unmask --quiet "${line#mask:}" || warn "couldn't unmask ${line#mask:}"; }
        done
        for line in "${lines[@]}"; do
            [[ -n $line ]] || continue
            unit=${line#*:}
            if run systemctl enable --now --quiet "$unit"; then did "$unit on"; else warn "couldn't turn $unit back on"; fi
        done
    fi
    if [[ -f $STATE/state-daemon.conf && ! -e $ALSA ]]; then
        run install -m 644 "$STATE/state-daemon.conf" "$ALSA"
        run systemctl restart alsa-state.service && did "ALSA: resident mixer daemon again"
    fi
    if [[ -e $SYSCTL ]]; then
        run rm -f "$SYSCTL"
        # put back the kernel's values for what we changed (sysctl --system
        # only applies files, it doesn't reset removed settings)
        run sysctl -q kernel.nmi_watchdog=1 vm.page-cluster=3 vm.watermark_boost_factor=15000 \
            vm.dirty_writeback_centisecs=500
        run sysctl -q --system
        did "kernel tuning removed"
    fi
    if [[ -e $NMCONF ]]; then
        run rm -f "$NMCONF"
        run systemctl reload NetworkManager.service && did "Wi-Fi power saving back to default (reconnect to apply)"
    fi
    if [[ -s $STATE/power-packages ]]; then
        mapfile -t pkgs <"$STATE/power-packages"
        profile=$(active_profile)
        if rpm -q --quiet power-profiles-daemon; then
            run dnf swap -y power-profiles-daemon tuned-ppd || warn "couldn't swap power-profiles-daemon back to tuned-ppd"
        fi
        run dnf install -y "${pkgs[@]}" || warn "couldn't reinstall ${pkgs[*]}"
        if run systemctl enable --now --quiet tuned.service tuned-ppd.service; then
            set_profile "$profile"
            did "power modes: tuned + tuned-ppd again"
        else
            warn "couldn't start tuned"
        fi
    fi
    if (( FAILED )); then
        echo "==> Not everything was undone (see ! above); $STATE is kept so you can run --undo again."
        exit 1
    fi
    run rm -rf "$STATE"
    echo "==> Done."
    exit 0
fi

# ── services ──
# unit | what it is | check that must pass before turning it off
unused() {
    case $1 in
        stratisd.service)       ! command -v stratis >/dev/null || [[ -z $(stratis pool list 2>/dev/null | tail -n +2) ]] ;;
        systemd-homed.service)  [[ $(homectl list 2>/dev/null) == "No home areas."* || -z $(homectl list --no-legend 2>/dev/null) ]] ;;
        ModemManager.service)   [[ $(mmcli -L 2>/dev/null) == *"No modems were found"* ]] ;;
        rsyslog.service)        [[ -d /var/log/journal ]] ;;   # journald already keeps logs on disk
        crond.service)          ! compgen -G '/var/spool/cron/*' >/dev/null \
                                    && ! grep -qsv '^\s*\(#\|$\|[A-Z_]*=\)' /etc/crontab ;;
        atd.service)            [[ -z $(atq 2>/dev/null) ]] ;;
        *)                      true ;;
    esac
}
# units (space-separated) | what it is | how: disable, or mask for units that
# something starts again over D-Bus (disabling alone isn't enough for those)
SERVICES=(
    "stratisd.service|Stratis storage daemon (no Stratis pools)|disable"
    "systemd-homed.service systemd-homed-activate.service|portable home directories (no homed users)|disable"
    "ModemManager.service|mobile broadband modems (none found)|disable"
    "rsyslog.service|second copy of the logs (journald keeps them)|disable"
    "smartd.service|disk health poller (single NVMe, no mail set up)|disable"
    "mcelog.service|machine-check logger (errors still reach the journal)|disable"
    "irqbalance.service|IRQ balancer (wakes the CPU every 10 s)|disable"
    "crond.service|cron (no cron jobs; Fedora uses systemd timers)|disable"
    "atd.service|'at' scheduler (no queued jobs)|disable"
    # Nautilus's network browsing (gvfsd-dnssd) starts avahi again over D-Bus
    "avahi-daemon.service avahi-daemon.socket|network discovery (mDNS): no network printers or .local names|mask"
)

is_off() {  # is_off HOW UNIT
    if [[ $1 == mask ]]; then [[ $(systemctl is-enabled "$2" 2>/dev/null || true) == masked ]] && ! systemctl is-active --quiet "$2"
    else ! systemctl is-enabled --quiet "$2" 2>/dev/null && ! systemctl is-active --quiet "$2"; fi
}
record() {  # record HOW UNIT: before the change, so --undo knows even if it fails halfway
    (( DRY )) && return 0
    grep -qxF "$1:$2" "$STATE/services" 2>/dev/null || echo "$1:$2" >>"$STATE/services"
}

echo "==> Services"
(( DRY )) || install -d -m 700 "$STATE"
for entry in "${SERVICES[@]}"; do
    IFS='|' read -r units what how <<<"$entry"
    read -ra list <<<"$units"
    unit=${list[0]}
    if ! systemctl cat "$unit" >/dev/null 2>&1; then skip "$unit: not installed"; continue; fi
    todo=()
    for u in "${list[@]}"; do
        if systemctl cat "$u" >/dev/null 2>&1 && ! is_off "$how" "$u"; then todo+=("$u"); fi
    done
    if (( ${#todo[@]} == 0 )); then ok "$unit already off"; continue; fi
    if (( DRY )) && [[ $unit == crond.service ]]; then
        printf '    [dry-run] crond.service: off if root finds no cron jobs\n'; continue
    fi
    if ! unused "$unit"; then skip "$unit: in use here, left on"; continue; fi
    for u in "${todo[@]}"; do record "$how" "$u"; done
    # mask (or disable) all of them, then stop them together, so none starts the other again
    if run systemctl "$how" --now --quiet "${todo[@]}"; then
        did "$unit off: $what"
    else
        warn "couldn't turn off ${todo[*]}; run setup/lean.sh again, or --undo"
    fi
done

echo "==> ALSA mixer state"
if [[ -e $ALSA ]]; then
    # keep the original, so --undo can put it back
    (( DRY )) || cp -a "$ALSA" "$STATE/state-daemon.conf"
    run systemctl stop alsa-state.service
    run rm -f "$ALSA"
    did "one-shot restore instead of the resident alsactl daemon (volumes are PipeWire's anyway)"
else
    ok "already one-shot"
fi

install_conf() {  # install_conf SRC DEST LABEL -> 0 if it changed
    if cmp -s "$1" "$2"; then ok "$3 in place"; return 1; fi
    run install -D -m 644 "$1" "$2"
    if command -v restorecon >/dev/null; then run restorecon "$2"; fi
    did "$3"
}

echo "==> Kernel tuning"
if install_conf "$HERE/lean/90-horizon-lean.conf" "$SYSCTL" "$SYSCTL"; then
    run sysctl -q --system
fi

echo "==> Wi-Fi power saving"
if install_conf "$HERE/lean/90-horizon-wifi-powersave.conf" "$NMCONF" "$NMCONF"; then
    run systemctl reload NetworkManager.service
    echo "    applies from the next Wi-Fi connection (or: nmcli radio wifi off && nmcli radio wifi on)"
fi

echo "==> Power profiles"
if rpm -q --quiet power-profiles-daemon && ! rpm -q --quiet tuned; then
    ok "power-profiles-daemon in place"
else
    profile=$(active_profile)
    pkgs=()
    for p in tuned tuned-ppd tuned-switcher; do rpm -q --quiet "$p" && pkgs+=("$p"); done
    # recorded before the change, so --undo can put back exactly these
    (( DRY )) || printf '%s\n' "${pkgs[@]}" >"$STATE/power-packages"
    ok_swap=1
    if rpm -q --quiet tuned-ppd; then
        run dnf swap -y tuned-ppd power-profiles-daemon || ok_swap=0
    elif ! rpm -q --quiet power-profiles-daemon; then
        run dnf install -y power-profiles-daemon || ok_swap=0
    fi
    if (( ok_swap )); then
        rest=()
        for p in tuned tuned-switcher; do rpm -q --quiet "$p" && rest+=("$p"); done
        # only these two: their helpers (kernel-tools, dmidecode, hdparm, ...) use
        # disk, not memory, and stay useful; `dnf autoremove` clears them
        if (( ${#rest[@]} )); then
            run dnf remove -y --setopt=clean_requirements_on_remove=False "${rest[@]}" \
                || warn "couldn't remove ${rest[*]}"
        fi
        run systemctl enable --now --quiet power-profiles-daemon.service
        set_profile "$profile"
        did "tuned + tuned-ppd -> power-profiles-daemon (~40 MB less)${profile:+; power mode kept: $profile}"
    else
        warn "couldn't install power-profiles-daemon; tuned is left as it was"
    fi
fi

if (( FAILED )); then
    echo "==> Finished with problems (see ! above). Undo with: setup/lean.sh --undo"
    exit 1
fi
echo "==> Done. Undo with: setup/lean.sh --undo"
