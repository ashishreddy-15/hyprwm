#!/usr/bin/env bash
# doas (OpenDoas) as the way to run things as root; sudo stays installed as
# the fallback. doas is a small program with a one-line config.
#
#   setup/doas.sh            install opendoas and /etc/doas.conf (with sudo,
#                            this once); the config is checked first
#   setup/doas.sh --check    as yourself: `doas true`, to see it works
#   setup/doas.sh --undo     the package's own doas.conf back (no remembered
#                            password); it says how to go back to sudo only
#   --dry-run                show what would happen
#
# The repo's scripts, the bar's upgrade button and the zsh aliases use doas
# once /etc/doas.conf exists, and sudo when it doesn't. sudo itself is left
# alone: it's there if doas ever stops working.
set -Eeuo pipefail
trap 'echo "error: setup/doas.sh line $LINENO: $BASH_COMMAND" >&2' ERR

DRY=0 CHECK=0 UNDO=0
for a in "$@"; do
    case $a in
        --dry-run)     DRY=1 ;;
        --check)       CHECK=1 ;;
        --undo)        UNDO=1 ;;
        -h|--help)     sed -n '2,/^set -E/{/^#/s/^# \{0,1\}//p}' "$0"; exit 0 ;;
        *) echo "unknown option: $a (see --help)" >&2; exit 2 ;;
    esac
done

HERE="$(dirname "$(realpath "$0")")"
SRC="$HERE/doas/doas.conf"
CONF=/etc/doas.conf
STATE=/var/lib/horizon-doas
MARK="installed by ~/hyprwm/setup/doas.sh"

run()  { if (( DRY )); then printf '    [dry-run] %s\n' "$*"; else "$@"; fi; }
die()  { echo "error: $*" >&2; exit 1; }
doas_ready() { command -v doas >/dev/null && [[ -e $CONF ]]; }
as_user() { (( EUID != 0 )) || die "run this as yourself, not as root"; }

# ── check ──
if (( CHECK )); then
    as_user
    doas_ready || die "doas isn't set up yet: run setup/doas.sh first"
    echo "==> doas true   (your password)"
    if doas true; then echo "==> doas works. Use it instead of sudo; sudo is still there as the fallback."
    else die "doas didn't work; sudo is unchanged"; fi
    exit 0
fi

# ── undo ──
if (( UNDO )); then
    as_user
    root=sudo
    echo "==> Back to sudo only"
    if $root test -f "$STATE/doas.conf.orig"; then
        run $root install -m 0400 -o root -g root "$STATE/doas.conf.orig" "$CONF"
        echo "    /etc/doas.conf is the package's own again"
    fi
    echo "    to stop the repo's scripts using doas altogether: $root rm $CONF"
    run $root rm -rf "$STATE"
    echo "==> Done. doas is still installed; the repo's scripts use doas only while /etc/doas.conf exists."
    exit 0
fi

# ── install ──
if (( ! DRY )) && (( EUID != 0 )); then exec sudo "$0" "$@"; fi
echo "==> opendoas"
if rpm -q --quiet opendoas; then echo "    installed"; else run dnf install -y opendoas; fi
if command -v doas >/dev/null; then
    doas -C "$SRC" || die "$SRC has a syntax error; nothing installed"
fi
echo "==> /etc/doas.conf"
if [[ -f $CONF ]] && ! grep -qF "$MARK" "$CONF" 2>/dev/null && [[ ! -f $STATE/doas.conf.orig ]]; then
    run install -d -m 700 "$STATE"
    run cp -a "$CONF" "$STATE/doas.conf.orig"        # the package's own, for --undo
fi
run install -m 0400 -o root -g root "$SRC" "$CONF"
if command -v restorecon >/dev/null; then run restorecon "$CONF"; fi
echo "==> Done. Next, as yourself: setup/doas.sh --check"
