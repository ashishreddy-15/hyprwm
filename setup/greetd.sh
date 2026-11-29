#!/usr/bin/env bash
# Login with greetd + tuigreet instead of SDDM.
#
# SDDM stays in memory for the whole session (sddm + sddm-helper, ~40 MB).
# greetd stays at ~3 MB, and the greeter (tuigreet, a text login on tty1 with
# a clock and a Hyprland / Sway session picker) exits once you're logged in.
#
#   config    setup/greetd/config.toml   -> /etc/greetd/config.toml
#   cache     setup/greetd/tuigreet.conf -> /etc/tmpfiles.d/horizon-tuigreet.conf
#   switch    the display manager becomes greetd.service (SDDM stays installed)
#
# Usage: setup/greetd.sh [--dry-run] [--test] [--undo]
#   --dry-run  show what would change
#   --test     show the greeter on a spare console (tty8) before switching:
#              look, but don't log in there (that would start a second
#              session). Ctrl+C in this terminal stops it.
#   (none)     install and switch (sudo); takes effect at the next boot, the
#              running session is left alone
#   --undo     back to the display manager that was there before (SDDM)
#
# If the login doesn't come up after a reboot: Ctrl+Alt+F3, log in on the
# text console, then  ~/hyprwm/setup/greetd.sh --undo  and reboot.
set -Eeuo pipefail
trap 'echo "error: setup/greetd.sh line $LINENO: $BASH_COMMAND" >&2' ERR

DRY=0 TEST=0 UNDO=0
for a in "$@"; do
    case $a in
        --dry-run) DRY=1 ;;
        --test)    TEST=1 ;;
        --undo)    UNDO=1 ;;
        -h|--help) sed -n '2,/^set -E/{/^#/s/^# \{0,1\}//p}' "$0"; exit 0 ;;
        *) echo "unknown option: $a (see --help)" >&2; exit 2 ;;
    esac
done

HERE="$(dirname "$(realpath "$0")")"
SRC="$HERE/greetd"
CONF=/etc/greetd/config.toml
TMPFILES=/etc/tmpfiles.d/horizon-tuigreet.conf
STATE=/var/lib/horizon-greetd
MARK="Horizon login: greetd + tuigreet"     # in our config.toml

# root through doas once setup/doas.sh has set it up, else sudo
if command -v doas >/dev/null && [[ -e /etc/doas.conf ]]; then AS_ROOT=doas; else AS_ROOT=sudo; fi
if (( ! DRY )) && (( EUID != 0 )); then exec "$AS_ROOT" "$0" "$@"; fi
run() { if (( DRY )); then printf '    [dry-run] %s\n' "$*"; else "$@"; fi; }

current_dm() { basename "$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null || echo none)"; }

# ── undo ──
if (( UNDO )); then
    prev=$(cat "$STATE/previous" 2>/dev/null || echo sddm.service)
    echo "==> Back to $prev"
    run systemctl disable --quiet greetd.service || true
    run systemctl enable --force --quiet "$prev"
    if [[ -f $STATE/config.toml.orig ]]; then run install -m 644 "$STATE/config.toml.orig" "$CONF"; fi
    run rm -f "$TMPFILES"
    run rm -rf "$STATE"
    echo "==> Done. $prev is the login again from the next boot (greetd and tuigreet stay installed)."
    exit 0
fi

# ── packages ──
missing=()
for p in greetd tuigreet; do rpm -q --quiet "$p" || missing+=("$p"); done
if (( ${#missing[@]} )); then
    echo "==> Installing ${missing[*]}"
    run dnf install "${missing[@]}"
fi

# ── test on tty8 ──
if (( TEST )); then
    (( DRY )) && { echo "    [dry-run] greetd on tty8 with $SRC/config.toml"; exit 0; }
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    sed 's/^vt = 1$/vt = 8/' "$SRC/config.toml" >"$tmp/config.toml"
    install -d -o greetd -g greetd -m 755 /var/cache/tuigreet
    back=$(cat /sys/class/tty/tty0/active)
    echo "==> The greeter is on tty8 now. Look, but don't log in there."
    echo "    Back to this desktop: Ctrl+Alt+F${back#tty}. Then Ctrl+C here to stop it."
    greetd --config "$tmp/config.toml" || true
    exit 0
fi

# ── install ──
echo "==> greetd config"
run install -d -m 700 "$STATE"
if [[ -f $CONF ]] && ! grep -qF "$MARK" "$CONF" && [[ ! -f $STATE/config.toml.orig ]]; then
    run cp -a "$CONF" "$STATE/config.toml.orig"      # the package's own, for --undo
fi
run install -D -m 644 "$SRC/config.toml" "$CONF"
run install -D -m 644 "$SRC/tuigreet.conf" "$TMPFILES"
run systemd-tmpfiles --create "$TMPFILES"
if command -v restorecon >/dev/null; then run restorecon -R "$CONF" "$TMPFILES" /var/cache/tuigreet; fi

echo "==> Display manager"
dm=$(current_dm)
if [[ $dm == greetd.service ]]; then
    echo "    greetd is already the display manager"
else
    [[ -f $STATE/previous ]] || { (( DRY )) || echo "$dm" >"$STATE/previous"; }
    [[ $dm == none ]] || run systemctl disable --quiet "$dm"
    run systemctl enable --force --quiet greetd.service
    echo "    $dm -> greetd.service"
fi
echo "==> Done. The new login appears at the next boot; this session is left alone."
echo "    If it doesn't come up: Ctrl+Alt+F3, log in, run ~/hyprwm/setup/greetd.sh --undo, reboot."
