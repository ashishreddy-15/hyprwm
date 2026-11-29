#!/usr/bin/env bash
# Login with greetd + tuigreet instead of SDDM: a plain text login on tty1, in
# a large Terminus console font.
#
# SDDM stays in memory for the whole session (sddm + sddm-helper, ~40 MB).
# greetd stays at ~3 MB, and tuigreet (user, password, the clock, and F3 for
# the session: Hyprland or Sway) exits once you're logged in. It remembers
# the last user and their session.
#
#   config    setup/greetd/config.toml    -> /etc/greetd/config.toml
#   cache     setup/greetd/tuigreet.conf  -> /etc/tmpfiles.d/horizon-tuigreet.conf
#             (/var/cache/tuigreet, labelled like greetd's home so SELinux
#              lets tuigreet save the last user there)
#   font      FONT=ter-v24n in /etc/vconsole.conf (Terminus 12x24; the
#             console's default 8x16 font is tiny on these screens). Text
#             consoles drawn by kmscon (Ctrl+Alt+F3...) keep their own font.
#   switch    the display manager becomes greetd.service (SDDM stays installed)
#   cleanup   removes what the graphical greeter tried before left behind
#
# Usage: setup/greetd.sh [--dry-run] [--test] [--undo]
#   --dry-run  show what would change
#   --test     show the greeter on a spare console (tty8) before switching:
#              look, but don't log in there (that would start a second
#              session). Come back, press Enter in this terminal to stop it.
#   (none)     install and switch (root); the login changes from the next
#              logout or boot, the running session is left alone
#   --undo     back to the display manager that was there before (SDDM), and
#              the console font from before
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
TEST_CONF=/etc/greetd/test-config.toml      # in /etc/greetd: SELinux lets greetd read it
TMPFILES=/etc/tmpfiles.d/horizon-tuigreet.conf
CACHE=/var/cache/tuigreet
VCONSOLE=/etc/vconsole.conf
FONT=ter-v24n      # Terminus 12x24 (32 was too large); ter-v20n, ter-v28n... also work
STATE=/var/lib/horizon-greetd
MARK="Horizon login: greetd"                # in our config.toml
# left behind by the graphical greeter tried before
OLD_LOOK=/etc/greetd/horizon
OLD_FONTS=/usr/local/share/fonts/horizon
ENVS=/etc/greetd/environments

# root through doas once setup/doas.sh has set it up, else sudo
if command -v doas >/dev/null && [[ -e /etc/doas.conf ]]; then AS_ROOT=doas; else AS_ROOT=sudo; fi
if (( ! DRY )) && (( EUID != 0 )); then exec "$AS_ROOT" "$0" "$@"; fi
run() { if (( DRY )); then printf '    [dry-run] %s\n' "$*"; else "$@"; fi; }

current_dm() { basename "$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null || echo none)"; }

# FONT= in vconsole.conf: replace the line, or add one
set_console_font() {
    if grep -q '^FONT=' "$VCONSOLE" 2>/dev/null; then run sed -i "s/^FONT=.*/FONT=\"$1\"/" "$VCONSOLE"
    else
        if (( DRY )); then echo "    [dry-run] add FONT=\"$1\" to $VCONSOLE"; else echo "FONT=\"$1\"" >>"$VCONSOLE"; fi
    fi
}

remove_gui_leftovers() {
    [[ -e $OLD_LOOK ]] && run rm -rf "$OLD_LOOK"
    if [[ -e $OLD_FONTS ]]; then run rm -rf "$OLD_FONTS"; run fc-cache -s; fi
    if [[ -f $STATE/environments.orig ]]; then run install -m 644 "$STATE/environments.orig" "$ENVS"; run rm -f "$STATE/environments.orig"
    elif [[ -f $ENVS ]] && grep -qx 'start-sway' "$ENVS" 2>/dev/null; then run rm -f "$ENVS"; fi
    return 0
}

# ── undo ──
if (( UNDO )); then
    prev=$(cat "$STATE/previous" 2>/dev/null || echo sddm.service)
    echo "==> Back to $prev"
    run systemctl disable --quiet greetd.service || true
    run systemctl enable --force --quiet "$prev"
    if [[ -f $STATE/config.toml.orig ]]; then run install -m 644 "$STATE/config.toml.orig" "$CONF"; fi
    if [[ -f $STATE/vconsole-font ]]; then
        set_console_font "$(cat "$STATE/vconsole-font")"
        run systemctl restart systemd-vconsole-setup.service
    fi
    semanage fcontext -l -C 2>/dev/null | grep -q "^$CACHE " && run semanage fcontext -d "$CACHE" || true
    run rm -f "$TMPFILES" "$TEST_CONF"
    remove_gui_leftovers
    run rm -rf "$STATE"
    echo "==> Done. $prev is the login again from the next boot (greetd and tuigreet stay installed)."
    exit 0
fi

# ── packages ──
missing=()
for p in greetd tuigreet terminus-fonts-console; do rpm -q --quiet "$p" || missing+=("$p"); done
if (( ${#missing[@]} )); then
    echo "==> Installing ${missing[*]}"
    run dnf install "${missing[@]}"
fi
run install -d -m 700 "$STATE"

# ── console font ──
echo "==> Console font: $FONT"
if [[ ! -f $STATE/vconsole-font ]] && (( ! DRY )); then
    # the font before, for --undo
    sed -n 's/^FONT="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' "$VCONSOLE" 2>/dev/null | head -1 >"$STATE/vconsole-font"
fi
set_console_font "$FONT"
run systemctl restart systemd-vconsole-setup.service      # the consoles that exist now

# ── tuigreet's memory (last user and session) ──
echo "==> tuigreet's cache"
run install -m 644 "$SRC/tuigreet.conf" "$TMPFILES"
run systemd-tmpfiles --create "$TMPFILES"
# greetd's home (/var/lib/greetd) is writable for the greeter under SELinux;
# label the cache the same, or tuigreet silently can't remember anything
semanage fcontext -l -C 2>/dev/null | grep -q "^$CACHE " || run semanage fcontext -a -e /var/lib/greetd "$CACHE"
run restorecon -R "$CACHE"

echo "==> Leftovers of the graphical greeter"
remove_gui_leftovers

# ── test on tty8 ──
# greetd runs as a service of its own here, as greetd.service does: started
# from this terminal it would sit inside your login session, and the greeter
# would get no seat of its own.
if (( TEST )); then
    (( DRY )) && { echo "    [dry-run] greetd on tty8 with $SRC/config.toml (as the unit horizon-greetd-test)"; exit 0; }
    stop_test() { systemctl stop horizon-greetd-test.service 2>/dev/null || true; rm -f "$TEST_CONF"; }
    trap stop_test EXIT
    stop_test                                         # a test left running earlier
    sed 's/^vt = 1$/vt = 8/' "$SRC/config.toml" >"$TEST_CONF"
    chmod 644 "$TEST_CONF"
    restorecon "$TEST_CONF" 2>/dev/null || true
    setfont -C /dev/tty8 "$FONT"                      # a new console starts with the kernel's font
    back=$(cat /sys/class/tty/tty0/active)
    systemd-run --quiet --collect --unit=horizon-greetd-test greetd --config "$TEST_CONF"
    echo "==> The greeter is on tty8 now. Look, but don't log in there."
    echo "    Come back with Ctrl+Alt+F${back#tty}, then press Enter here to stop it."
    read -r _ </dev/tty || true
    if ! systemctl is-active --quiet horizon-greetd-test.service; then
        echo "    It had already stopped. Its log:"
        journalctl -u horizon-greetd-test --no-pager -n 15 -o cat || true
    fi
    exit 0
fi

# ── greetd config ──
echo "==> greetd config"
if [[ -f $CONF ]] && ! grep -qF "$MARK" "$CONF" && [[ ! -f $STATE/config.toml.orig ]]; then
    run cp -a "$CONF" "$STATE/config.toml.orig"      # the package's own, for --undo
fi
run install -D -m 644 "$SRC/config.toml" "$CONF"
run restorecon "$CONF"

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
