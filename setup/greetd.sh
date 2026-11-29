#!/usr/bin/env bash
# Login with greetd instead of SDDM: gtkgreet in cage, in the Horizon look.
#
# SDDM stays in memory for the whole session (sddm + sddm-helper, ~40 MB).
# greetd stays at ~3 MB; the greeter (gtkgreet, a GTK login card, inside cage,
# a small Wayland kiosk) runs only at the login screen and exits once you're
# logged in. It shows on one screen (the last one connected: the external
# monitor when it's plugged in): your wallpaper, the clock, user, password
# and the session (Hyprland or Sway), in Maple Mono and the Horizon palette.
#
#   config    setup/greetd/config.toml     -> /etc/greetd/config.toml
#   sessions  setup/greetd/environments    -> /etc/greetd/environments
#   look      setup/greetd/gtkgreet.css    -> /etc/greetd/horizon/gtkgreet.css
#             the wallpaper (2560 px)      -> /etc/greetd/horizon/background.jpg
#             Maple Mono NF                -> /usr/local/share/fonts/horizon/
#               (the greeter's user can't read your home)
#   switch    the display manager becomes greetd.service (SDDM stays installed)
#
# Usage: setup/greetd.sh [--dry-run] [--test] [--undo]
#   --dry-run  show what would change
#   --test     install the look, then show the greeter on a spare console
#              (tty8) before switching: look, but don't log in there (that
#              would start a second session). Ctrl+C in this terminal stops it.
#   (none)     install and switch (root); takes effect at the next boot, the
#              running session is left alone. Run it again after changing
#              the files above.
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
REPO="$(dirname "$HERE")"
CONF=/etc/greetd/config.toml
ENVS=/etc/greetd/environments
LOOK=/etc/greetd/horizon
FONTS=/usr/local/share/fonts/horizon
OLD_TMPFILES=/etc/tmpfiles.d/horizon-tuigreet.conf      # from the tuigreet version
STATE=/var/lib/horizon-greetd
MARK="Horizon login: greetd"                            # in our config.toml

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
    if [[ -f $STATE/environments.orig ]]; then run install -m 644 "$STATE/environments.orig" "$ENVS"; fi
    run rm -rf "$LOOK" "$FONTS" "$OLD_TMPFILES"
    run fc-cache -s
    run rm -rf "$STATE"
    echo "==> Done. $prev is the login again from the next boot (greetd, cage and gtkgreet stay installed)."
    exit 0
fi

# ── packages ──
missing=()
for p in greetd cage gtkgreet ImageMagick; do rpm -q --quiet "$p" || missing+=("$p"); done
if (( ${#missing[@]} )); then
    echo "==> Installing ${missing[*]}"
    run dnf install "${missing[@]}"
fi

# ── the look: stylesheet, wallpaper, font ──
# the user who ran this (through doas or sudo): the fonts come from their home
user=${DOAS_USER:-${SUDO_USER:-$(id -un)}}
user_home=$(getent passwd "$user" | cut -d: -f6)
echo "==> The look"
run install -d -m 700 "$STATE"
run install -d -m 755 "$LOOK" "$FONTS"
run install -m 644 "$SRC/gtkgreet.css" "$LOOK/gtkgreet.css"
# 2560 px wide is enough for the 27" screen and keeps it small
run magick "$REPO/hypr/.config/hypr/wallpaper.jpg" -resize '2560x>' -strip -quality 88 "$LOOK/background.jpg"
run chmod 644 "$LOOK/background.jpg"
for w in ExtraLight Regular Medium; do
    font=$(find "$user_home/.local/share/fonts" /usr/share/fonts -name "MapleMono-NF-$w.ttf" -print -quit 2>/dev/null || true)
    if [[ -n $font ]]; then run install -m 644 "$font" "$FONTS/"
    else echo "    warning: MapleMono-NF-$w.ttf not found (the login falls back to another font)" >&2; fi
done
run fc-cache -s "$FONTS"
if command -v restorecon >/dev/null; then run restorecon -R "$LOOK" "$FONTS"; fi

# ── test on tty8 ──
if (( TEST )); then
    (( DRY )) && { echo "    [dry-run] greetd on tty8 with $SRC/config.toml"; exit 0; }
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    sed 's/^vt = 1$/vt = 8/' "$SRC/config.toml" >"$tmp/config.toml"
    [[ -f $ENVS ]] || install -m 644 "$SRC/environments" "$ENVS"
    back=$(cat /sys/class/tty/tty0/active)
    echo "==> The greeter is on tty8 now. Look, but don't log in there."
    echo "    Back to this desktop: Ctrl+Alt+F${back#tty}. Then Ctrl+C here to stop it."
    greetd --config "$tmp/config.toml" || true
    exit 0
fi

# ── greetd config and sessions ──
echo "==> greetd config"
if [[ -f $CONF ]] && ! grep -qF "$MARK" "$CONF" && [[ ! -f $STATE/config.toml.orig ]]; then
    run cp -a "$CONF" "$STATE/config.toml.orig"      # the package's own, for --undo
fi
if [[ -f $ENVS && ! -f $STATE/environments.orig ]]; then
    run cp -a "$ENVS" "$STATE/environments.orig"
fi
run install -D -m 644 "$SRC/config.toml" "$CONF"
run install -m 644 "$SRC/environments" "$ENVS"
run rm -f "$OLD_TMPFILES"                            # tuigreet's cache folder, no longer used
if command -v restorecon >/dev/null; then run restorecon "$CONF" "$ENVS"; fi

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
echo "==> Done. The new login appears the next time you log out or boot; this session is left alone."
echo "    If it doesn't come up: Ctrl+Alt+F3, log in, run ~/hyprwm/setup/greetd.sh --undo, reboot."
