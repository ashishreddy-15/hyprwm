#!/usr/bin/env bash
# Installer for hyprwm (Horizon): Hyprland + Quickshell on Fedora.
#
#   packages   the sdegler/hyprland COPR (limited to the Hyprland stack)
#              and everything the configs and scripts call
#   fonts      Maple Mono and Maple Mono NF, pinned by SHA-256
#   configs    stow hypr foot kitty quickshell systemd zsh fastfetch into ~ (files in the way
#              are moved to ~/.horizon-backup/<time>/ and recorded)
#   extras     --wacom, --sddm, --boot (asks about the two themes)
#   verify     power service, fonts, commands, Hyprland config
#
# Usage: ./install.sh [options]
#   --dry-run         show what would be done, change nothing
#   -y, --yes         don't ask; dnf also accepts new repo signing keys
#   --wacom           also set up the Wacom pad buttons (udev rule)
#   --sddm            also install the login theme (setup/sddm.sh)
#   --boot            also install the GRUB and Plymouth themes (setup/boot.sh;
#                     rebuilds the initramfs, read the README first)
#   --greetd          log in with greetd (tuigreet, a text login) instead of SDDM
#                     (setup/greetd.sh; ~40 MB less for the whole session)
#   --lean            also turn off unused system services and tune for
#                     idle power (setup/lean.sh; --dry-run there shows what)
#   --themes          both themes: --sddm and --boot
#   --no-themes       neither theme, and don't ask
#   --skip-packages   leave dnf and the COPR alone
#   --skip-fonts      don't download Maple Mono
#   --restart         forget saved progress and run every step again
#   --status          show saved progress and exit
#   --uninstall       unlink the configs and restore the backed-up files
#   -h, --help        this text
#
# If it stops (error, Ctrl+C, power cut), run ./install.sh again. It restores
# the options of the unfinished run, checks what is really in place and
# continues from there.
#
# Run it as your own user; it uses sudo only where needed.
# Exit status: 0 done, 1 failed, 2 bad usage, 130 interrupted.

# steps and trap handlers are called by name, which ShellCheck can't follow
# shellcheck disable=SC2329
set -Eeuo pipefail
shopt -s inherit_errexit
unset CDPATH

# ═══ settings ═══════════════════════════════════════════════════════════════

REPO="$(dirname -- "$(realpath -- "${BASH_SOURCE[0]}")")"
readonly REPO
readonly STOW_PACKAGES=(hypr foot kitty quickshell systemd zsh fastfetch)

readonly COPR=sdegler/hyprland
readonly COPR_ID="copr:copr.fedorainfracloud.org:sdegler:hyprland"
# only these come from the COPR, so it can't replace Fedora's waybar or kitty
readonly COPR_ONLY='hypr*,aquamarine*,xdg-desktop-portal-hyprland*,glaze*'
readonly COPR_RESULTS="https://download.copr.fedorainfracloud.org/results/$COPR"

# To update the font: change the version, then set both hashes to the output of
# sha256sum on the new release's zips.
readonly FONT_VERSION=v7.9
readonly FONT_URL="https://github.com/subframe7536/maple-font/releases/download/$FONT_VERSION"
readonly FONT_NAMES=(MapleMono-TTF MapleMono-NF)   # "Maple Mono", "Maple Mono NF"
declare -rA FONT_SHA256=(
    [MapleMono-TTF]=3a35f8f0669bef3dded9df208cc4526a6f7573210e134816e9084a8981271d75
    [MapleMono-NF]=59098b87c895d871635d37680e88000ae2b2b25b55428195b228ec589e35fb89
)
readonly FONT_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/maple-mono"

readonly STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/horizon-install"
readonly SESSION="$STATE_DIR/session"        # exists while a run is unfinished
readonly DONE_DIR="$STATE_DIR/done"          # fingerprints of finished extras
readonly MANIFEST="$STATE_DIR/backups.tsv"   # original path <TAB> backup path
readonly LOG="$STATE_DIR/install.log"
readonly BACKUP_ROOT="$HOME/.horizon-backup"
readonly WACOM_RULE=/etc/udev/rules.d/70-wacom-pad.rules

readonly MIN_ROOT_MB=2048 MIN_HOME_MB=1024

# options that are saved so that a resumed run does the same job
readonly SAVED_OPTS=(PACKAGES FONTS WACOM SDDM BOOT LEAN GREETD)
DRY=0 YES=0 RESTART=0 MODE=install
PACKAGES=1 FONTS=1 WACOM=0 SDDM=0 BOOT=0 LEAN=0 GREETD=0
ASK_THEMES=1

CURRENT_STEP="startup"
TMP_DIRS=()
WARNINGS=()
FAILED=()
SUDO_PID=""
# root through doas once setup/doas.sh has set it up, else sudo
if command -v doas >/dev/null && [[ -e /etc/doas.conf ]]; then AS_ROOT=doas; else AS_ROOT=sudo; fi
SESSION_OPEN=0

# ═══ output ═════════════════════════════════════════════════════════════════

if [[ -t 1 && -z ${NO_COLOR:-} && ${TERM:-dumb} != dumb ]]; then
    C_B=$'\e[1m' C_G=$'\e[32m' C_Y=$'\e[33m' C_R=$'\e[31m' C_0=$'\e[0m'
else
    C_B="" C_G="" C_Y="" C_R="" C_0=""
fi

log()  { if (( ! DRY )) && [[ -d $STATE_DIR ]]; then printf '%(%F %T)T %s\n' -1 "$*" >>"$LOG"; fi; }
note() { printf '    %s\n' "$*"; log "    $*"; }
ok()   { printf '    %s✓%s %s\n' "$C_G" "$C_0" "$*"; log "ok  $*"; }
warn() { printf '    %swarning:%s %s\n' "$C_Y" "$C_0" "$*" >&2; log "warning: $*"; WARNINGS+=("$*"); }
die()  { printf '%serror:%s %s\n' "$C_R" "$C_0" "$*" >&2; log "error: $*"; exit 1; }

# run CMD...: do it (and log it), or only print it on a dry run
run() {
    if (( DRY )); then printf '    [dry-run]'; printf ' %q' "$@"; printf '\n'; return 0; fi
    log "run: $*"
    "$@"
}

usage() { sed -n '2,/^$/{s/^# \{0,1\}//p}' "$REPO/install.sh"; }

# ═══ safety net ═════════════════════════════════════════════════════════════

on_error() {
    local code=$? line=$1 cmd=$2
    # only report once, from the main shell
    (( BASH_SUBSHELL == 0 )) || return "$code"
    printf '\n%sfailed%s during "%s" (line %s, exit %s): %s\n' \
        "$C_R" "$C_0" "$CURRENT_STEP" "$line" "$code" "$cmd" >&2
    log "failed during $CURRENT_STEP: line $line, exit $code: $cmd"
}

on_signal() {
    printf '\n%sinterrupted%s during "%s"\n' "$C_Y" "$C_0" "$CURRENT_STEP" >&2
    log "interrupted ($1) during $CURRENT_STEP"
    exit 130
}

on_exit() {
    local code=$?
    trap - EXIT ERR
    if [[ $SUDO_PID =~ ^[0-9]+$ ]]; then kill "$SUDO_PID" 2>/dev/null || true; fi
    if (( ${#TMP_DIRS[@]} )); then rm -rf -- "${TMP_DIRS[@]}"; fi
    if (( code != 0 && SESSION_OPEN )); then
        printf '\nProgress is saved. Fix the problem if there is one, then run %s./install.sh%s again to continue.\n' \
            "$C_B" "$C_0" >&2
        printf 'Log: %s\n' "$LOG" >&2
    fi
    exit "$code"
}

new_tmp() {  # new_tmp VAR [PARENT]  -> a temp dir that is removed on exit
    local -n _out=$1
    _out=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/horizon.XXXXXX")
    TMP_DIRS+=("$_out")
}

confirm() {  # confirm QUESTION  (default: no)
    (( YES || DRY )) && return 0
    [[ -t 0 ]] || die "no terminal to ask on; use --yes to run unattended"
    local reply
    read -rp "$1 [y/N] " reply
    [[ $reply == [yY] || $reply == [yY][eE][sS] ]]
}

lock() {
    # One installer at a time. Child commands inherit the lock on purpose: if the
    # installer is killed while dnf still runs, a new run must wait for it.
    exec 9>"$STATE_DIR/lock"
    flock -n 9 || die "another install.sh, or a command it started (such as dnf), is still running. Wait for it, then run again."
}

init_state() {
    (( DRY )) && return 0
    ( umask 077; mkdir -p -- "$STATE_DIR" "$DONE_DIR"; touch "$LOG" "$MANIFEST" )
    lock
}

need_sudo() {
    (( DRY )) && return 0
    [[ -z $SUDO_PID ]] || return 0
    command -v "$AS_ROOT" >/dev/null || die "$AS_ROOT is needed"
    note "some steps need root ($AS_ROOT)"
    if [[ $AS_ROOT == doas ]]; then
        # doas remembers the password for 5 minutes in this terminal (persist)
        doas true || die "doas authentication failed"
        SUDO_PID=none
        return 0
    fi
    sudo -v || die "sudo authentication failed"
    # keep the ticket fresh during long downloads; ends with this script
    ( while kill -0 "$$" 2>/dev/null; do sudo -n true 2>/dev/null || exit 0; sleep 50; done ) \
        9>&- >/dev/null 2>&1 &
    SUDO_PID=$!
}

fetch() {  # fetch URL FILE   (HTTPS only, retried, resumes nothing half-written)
    curl --fail --silent --show-error --location \
         --proto '=https' --proto-redir '=https' --tlsv1.2 \
         --connect-timeout 20 --speed-time 60 --speed-limit 1024 \
         --retry 3 --retry-delay 2 --retry-all-errors \
         --output "$2" "$1"
}

# ═══ saved progress ═════════════════════════════════════════════════════════

save_session() {
    (( DRY )) && return 0
    local o tmp="$SESSION.tmp"
    for o in "${SAVED_OPTS[@]}"; do printf '%s=%s\n' "$o" "${!o}"; done >"$tmp"
    mv -f -- "$tmp" "$SESSION"     # atomic: never a half-written file
    SESSION_OPEN=1
}

# The file is parsed, never sourced: only known names with value 0 or 1 count.
load_session() {
    local name value
    while IFS='=' read -r name value; do
        [[ " ${SAVED_OPTS[*]} " == *" $name "* && $value == [01] ]] || continue
        printf -v "$name" '%s' "$value"
    done <"$SESSION"
}

fingerprint() {  # fingerprint PATH...  -> one hash over all files below them
    find "$@" -type f ! -path '*/__pycache__/*' -print0 | LC_ALL=C sort -z \
        | xargs -0 sha256sum | sha256sum | cut -d' ' -f1
}

is_done()   { [[ -f $DONE_DIR/$1 && $(<"$DONE_DIR/$1") == "$2" ]]; }
mark_done() { (( DRY )) || printf '%s\n' "$2" >"$DONE_DIR/$1"; }

show_status() {
    if [[ -f $SESSION ]]; then
        echo "Unfinished run, with these options:"
        sed 's/^/    /' "$SESSION"
        echo "Run ./install.sh to continue it."
    else
        echo "No unfinished run."
    fi
    if [[ -f $LOG ]]; then
        echo "Last log lines ($LOG):"
        tail -n 8 "$LOG" | sed 's/^/    /'
    fi
}

# ═══ preflight ══════════════════════════════════════════════════════════════

free_mb() { df -Pm -- "$1" | awk 'NR==2 {print $4}'; }

package_list() {
    local pkgs=(
        # Hyprland stack (COPR)
        hyprland hyprlock hypridle hyprpicker hyprpolkitagent hyprsunset
        xdg-desktop-portal-hyprland
        # shell, terminal, file manager
        quickshell qt6-qt5compat qt6-qtmultimedia qt6-qtsvg foot nautilus
        xdg-desktop-portal-gtk papirus-icon-theme papirus-icon-theme-dark
        # used by the binds, the bar and the scripts
        stow swaybg jq grim slurp wl-clipboard cliphist wtype wf-recorder
        brightnessctl ddcutil playerctl qalculate libnotify
        network-manager-applet blueman wireplumber upower
        xdg-user-dirs glib2 gsettings-desktop-schemas fontconfig procps-ng util-linux
        pciutils python3-gobject
        # the shell: zsh with its two plugins, fzf, zoxide, fd, bat, and fastfetch
        zsh zsh-autosuggestions zsh-syntax-highlighting fzf zoxide fd-find bat fastfetch
        # needed by this installer
        curl unzip
    )
    # power modes (bar, Quick settings): power-profiles-daemon once
    # setup/lean.sh has replaced tuned with it, else Fedora's tuned-ppd
    if rpm -q --quiet power-profiles-daemon; then pkgs+=(power-profiles-daemon)
    else pkgs+=(tuned tuned-ppd); fi
    if (( WACOM )); then pkgs+=(python3-evdev); fi
    if (( GREETD )); then pkgs+=(greetd tuigreet terminus-fonts-console); fi
    if (( SDDM ));  then pkgs+=(sddm ImageMagick); fi
    if (( BOOT ));  then pkgs+=(plymouth-plugin-script python3-pillow grub2-tools-extra); fi
    printf '%s\n' "${pkgs[@]}"
}

missing_packages() {
    local p
    while read -r p; do rpm -q --quiet "$p" || printf '%s\n' "$p"; done < <(package_list)
}

# Untracked files inside a stow package would be linked into the home directory
# (a stray cache, an editor file, something secret).
check_clean_packages() {
    command -v git >/dev/null && git -C "$REPO" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0
    local extra
    extra=$(git -C "$REPO" ls-files --others --exclude-standard -- "${STOW_PACKAGES[@]}")
    [[ -z $extra ]] && return 0
    printf '%s\n' "$extra" | head -10 | sed 's/^/      /' >&2
    die "untracked files in the stow packages (above) would be linked into your home. Remove them, or 'git add' the ones you want."
}

preflight() {
    CURRENT_STEP=preflight
    local ID="" VERSION_ID="" arch p
    # shellcheck source=/dev/null
    . /etc/os-release
    [[ $ID == fedora ]] || die "this installer only supports Fedora (found: ${ID:-unknown})"
    [[ ! -e /run/ostree-booted ]] || die "Fedora Atomic (Sway Atomic, Silverblue, ...) isn't supported"
    arch=$(uname -m)
    [[ $arch == x86_64 || $arch == aarch64 ]] || die "unsupported architecture: $arch"
    [[ -d $HOME && -w $HOME ]] || die "HOME ($HOME) isn't a writable directory"
    for p in "${STOW_PACKAGES[@]}"; do
        [[ -d $REPO/$p ]] || die "$REPO/$p is missing; run install.sh from a complete clone"
    done
    for p in realpath flock find sha256sum df rpm; do
        command -v "$p" >/dev/null || die "$p is needed"
    done
    check_clean_packages

    (( $(free_mb "$HOME") >= MIN_HOME_MB )) || die "less than $MIN_HOME_MB MB free in $HOME"
    if (( PACKAGES )); then
        command -v dnf >/dev/null || die "dnf not found"
        (( $(free_mb /) >= MIN_ROOT_MB )) || die "less than $MIN_ROOT_MB MB free on /"
        if [[ -n $(missing_packages) ]]; then
            command -v curl >/dev/null || die "curl is needed: sudo dnf install curl"
            fetch "$COPR_RESULTS/fedora-$VERSION_ID-$arch/repodata/repomd.xml" /dev/null \
                || die "can't reach the $COPR COPR for fedora-$VERSION_ID-$arch (offline, or no build for this release)"
        fi
    fi
    ok "Fedora $VERSION_ID $arch, disk space and repo files look fine"
}

# ═══ steps ══════════════════════════════════════════════════════════════════
# Every step first looks at the real system and only does what is missing, so
# running it again is always safe.

step_packages() {
    local missing pkgs yes=()
    mapfile -t missing < <(missing_packages)
    if (( ${#missing[@]} == 0 )); then ok "all packages are installed"; return; fi
    note "${#missing[@]} package(s) to install"
    note "this enables the third-party COPR \"$COPR\": its packages are not reviewed by Fedora"
    if (( YES )); then yes=(-y); fi
    need_sudo
    run "$AS_ROOT" dnf "${yes[@]}" copr enable "$COPR"
    # set the filter before anything is installed from the COPR
    run "$AS_ROOT" dnf config-manager setopt "$COPR_ID.includepkgs=$COPR_ONLY"
    mapfile -t pkgs < <(package_list)
    if ! run "$AS_ROOT" dnf "${yes[@]}" install "${pkgs[@]}"; then
        die "dnf didn't finish. If it was cut off mid-install, check with 'sudo dnf check' before retrying."
    fi
    (( DRY )) && return 0
    mapfile -t missing < <(missing_packages)
    (( ${#missing[@]} == 0 )) || die "still not installed: ${missing[*]}"
    ok "packages installed"
}

install_font() {  # install_font NAME  (a release asset, without .zip)
    local name=$1 dest="$FONT_DIR/$1" want=${FONT_SHA256[$1]} tmp
    if [[ -f $dest/.sha256 && $(<"$dest/.sha256") == "$want" ]]; then
        ok "$name $FONT_VERSION already installed"; return
    fi
    if (( DRY )); then note "[dry-run] download $FONT_URL/$name.zip, verify, install to $dest"; return; fi
    mkdir -p -- "$FONT_DIR"
    # staged next to the destination, so the final move is atomic
    new_tmp tmp "$FONT_DIR"
    note "$name: downloading $FONT_VERSION"
    fetch "$FONT_URL/$name.zip" "$tmp/font.zip" || die "download failed: $name.zip"
    printf '%s  %s\n' "$want" "$tmp/font.zip" | sha256sum --check --status \
        || die "$name.zip doesn't match the pinned SHA-256; not installing it"
    unzip -q "$tmp/font.zip" -d "$tmp/out"
    printf '%s\n' "$want" >"$tmp/out/.sha256"
    chmod 755 "$tmp/out"
    rm -rf -- "$dest"          # only ever our own, older or incomplete copy
    mv -- "$tmp/out" "$dest"
    ok "$name installed"
}

step_fonts() {
    local name
    for name in "${FONT_NAMES[@]}"; do install_font "$name"; done
    run fc-cache -f "$FONT_DIR"
}

repo_files() {  # NUL-separated list of the files stow will link from package $1
    find "$REPO/$1" -type f ! -path '*/__pycache__/*' ! -name '*.bak' ! -name '*.bak.*' \
         ! -name '*~' ! -name '*.sw[po]' -print0
}

# A linked directory such as ~/.config/hypr -> ~/dotfiles/hypr must not be
# written through: that would move files out of someone's other repo.
check_linked_dirs() {  # check_linked_dirs REL
    local dir=${1%/*}
    while [[ $dir == */* && $dir != .config/systemd && $dir != .config/systemd/user ]]; do
        if [[ -L $HOME/$dir && $(realpath -m -- "$HOME/$dir") != "$REPO"/* ]]; then
            die "$HOME/$dir is a link to $(realpath -m -- "$HOME/$dir"). Move that link aside, then run again."
        fi
        dir=${dir%/*}
    done
}

step_configs() {
    command -v stow >/dev/null || (( DRY )) || die "stow isn't installed (run without --skip-packages)"

    local p src rel dst backup_dir conflicts=()
    for p in "${STOW_PACKAGES[@]}"; do
        while IFS= read -r -d '' src; do
            rel=${src#"$REPO/$p/"}
            dst="$HOME/$rel"
            check_linked_dirs "$rel"
            [[ -e $dst || -L $dst ]] || continue
            # already ours
            [[ $(realpath -m -- "$dst") == "$(realpath -- "$src")" ]] && continue
            conflicts+=("$rel")
        done < <(repo_files "$p")
    done

    if (( ${#conflicts[@]} )); then
        backup_dir="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)-$$"
        note "${#conflicts[@]} existing file(s) will be moved to $backup_dir"
        for rel in "${conflicts[@]}"; do
            run mkdir -p -- "$(dirname -- "$backup_dir/$rel")"
            # recorded before the move, so a cut-off run can still be undone
            if (( ! DRY )); then printf '%s\t%s\n' "$HOME/$rel" "$backup_dir/$rel" >>"$MANIFEST"; fi
            run mv -- "$HOME/$rel" "$backup_dir/$rel"
        done
    fi

    if (( DRY )); then
        note "[dry-run] stow --restow ${STOW_PACKAGES[*]}"
        return
    fi
    # from inside the repo, so stow reads .stowrc
    ( cd -- "$REPO" && stow --dir="$REPO" --target="$HOME" --restow "${STOW_PACKAGES[@]}" )
    ok "linked: ${STOW_PACKAGES[*]}"
    systemctl --user daemon-reload || warn "systemctl --user daemon-reload failed; log out and in"
    # the terminal: foot's server starts on the first window you open
    systemctl --user enable --quiet foot-server.socket \
        || warn "couldn't enable foot-server.socket; terminals fall back to plain foot"
}

step_wacom() {
    local tmp
    new_tmp tmp
    cat >"$tmp/rule" <<'RULES'
SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="Wacom Intuos BT S Pad", TAG+="uaccess"
KERNEL=="uinput", SUBSYSTEM=="misc", TAG+="uaccess", OPTIONS+="static_node=uinput"
RULES
    note "this lets the logged-in user read the pad and create virtual input devices (/dev/uinput)"
    if cmp -s "$tmp/rule" "$WACOM_RULE"; then
        ok "$WACOM_RULE is in place"
    elif [[ -e $WACOM_RULE ]]; then
        warn "$WACOM_RULE exists with other content; left as it is"
        return
    else
        need_sudo
        run "$AS_ROOT" install -m 644 -o root -g root -- "$tmp/rule" "$WACOM_RULE"
        mark_done wacom-rule created      # so --uninstall only removes our own
    fi
    # repeated every time: a cut-off run may have stopped before the reload
    need_sudo
    run "$AS_ROOT" udevadm control --reload
    run "$AS_ROOT" udevadm trigger --subsystem-match=input --subsystem-match=misc
}

step_sddm() {
    local fp
    fp=$(fingerprint "$REPO/setup/sddm.sh" "$REPO/setup/sddm" "$REPO/hypr/.config/hypr/wallpaper.jpg")
    if is_done sddm "$fp" && [[ -f /usr/share/sddm/themes/horizon/Main.qml \
                              && -f /etc/sddm.conf.d/20-horizon.conf ]]; then
        ok "login theme is up to date"; return
    fi
    if (( DRY )); then note "[dry-run] $REPO/setup/sddm.sh"; return; fi
    need_sudo
    if "$REPO/setup/sddm.sh"; then mark_done sddm "$fp"
    else FAILED+=("login theme (setup/sddm.sh)"); fi
}

step_boot() {
    local fp status=0
    fp=$(fingerprint "$REPO/setup/boot.sh" "$REPO/setup/boot" "$REPO/hypr/.config/hypr/wallpaper.jpg")
    if is_done boot "$fp" && [[ $(plymouth-set-default-theme 2>/dev/null) == horizon ]]; then
        ok "boot themes are up to date"; return
    fi
    if (( DRY )); then note "[dry-run] $REPO/setup/boot.sh"; return; fi
    confirm "Change the boot screens and rebuild the initramfs now?" || { note "skipped"; return; }
    need_sudo
    # Stopping an initramfs rebuild halfway can leave the machine unbootable,
    # so Ctrl+C and hang-ups are ignored (also by the child) until it is done.
    note "Ctrl+C is disabled during this step; don't power off"
    trap '' INT TERM HUP
    "$REPO/setup/boot.sh" || status=$?
    set_signal_traps
    # boot.sh exits 0 even when it skips a part, so check the splash is there
    if (( status == 0 )) && [[ $(plymouth-set-default-theme 2>/dev/null) == horizon ]]; then
        mark_done boot "$fp"
    else
        FAILED+=("boot themes (setup/boot.sh)")
    fi
}

step_greetd() {
    # setup/greetd.sh checks what is in place itself; the switch applies at the next boot
    if (( DRY )); then "$REPO/setup/greetd.sh" --dry-run; return; fi
    need_sudo
    "$AS_ROOT" "$REPO/setup/greetd.sh" || FAILED+=("login with greetd (setup/greetd.sh)")
}

step_lean() {
    # setup/lean.sh checks each change itself, so running it again is safe
    if (( DRY )); then "$REPO/setup/lean.sh" --dry-run; return; fi
    need_sudo
    "$AS_ROOT" "$REPO/setup/lean.sh" || FAILED+=("lower resource use (setup/lean.sh)")
}

step_verify() {
    # power modes (bar, Quick settings): tuned through tuned-ppd, or
    # power-profiles-daemon once setup/lean.sh has swapped them
    local unit off=() units=(tuned.service tuned-ppd.service)
    if rpm -q --quiet power-profiles-daemon; then units=(power-profiles-daemon.service); fi
    for unit in "${units[@]}"; do
        { systemctl is-enabled --quiet "$unit" && systemctl is-active --quiet "$unit"; } || off+=("$unit")
    done
    if (( ${#off[@]} )); then
        need_sudo
        run "$AS_ROOT" systemctl enable --now "${off[@]}" \
            || warn "couldn't enable ${off[*]}; the power profile switch won't work"
    fi
    (( DRY )) && return 0

    local f c families missing=()
    families=$(fc-list : family | tr ',' '\n')
    for f in "Maple Mono NF" "Maple Mono"; do
        grep -qxF "$f" <<<"$families" || warn "font \"$f\" not found"
    done
    for c in Hyprland hyprctl hypridle hyprlock hyprsunset qs foot footclient zsh stow swaybg jq grim slurp wl-copy \
             cliphist wtype wf-recorder brightnessctl ddcutil playerctl qalc notify-send \
             nm-applet blueman-applet wpctl nautilus; do
        command -v "$c" >/dev/null || missing+=("$c")
    done
    (( ${#missing[@]} == 0 )) || warn "commands not found: ${missing[*]}"
    (command -v zen-browser >/dev/null || command -v zen >/dev/null || [[ -x "$HOME/.local/opt/zen/zen" ]]) \
        || warn "Zen Browser not found: install it, or change the Super+W bind in modules/binds.lua"
    if command -v Hyprland >/dev/null; then
        if f=$(Hyprland --verify-config -c "$HOME/.config/hypr/hyprland.lua" 2>&1); then
            ok "Hyprland config is valid"
        else
            printf '%s\n' "$f" | tail -20
            FAILED+=("Hyprland config check")
        fi
    fi
}

# ═══ uninstall ══════════════════════════════════════════════════════════════

uninstall() {
    CURRENT_STEP=uninstall
    confirm "Unlink the Horizon configs and restore your backed-up files?" || return 0
    command -v stow >/dev/null || die "stow isn't installed"
    run stow --dir="$REPO" --target="$HOME" --delete "${STOW_PACKAGES[@]}"

    if [[ -s $MANIFEST ]]; then
        local dst bak
        declare -A seen=()
        # the first entry for a path is the original; later ones stay in the backup
        while IFS=$'\t' read -r dst bak; do
            [[ -n $dst && -z ${seen[$dst]:-} ]] || continue
            seen[$dst]=1
            [[ -e $bak || -L $bak ]] || continue
            if [[ -e $dst || -L $dst ]]; then warn "$dst exists; backup stays at $bak"; continue; fi
            run mkdir -p -- "$(dirname -- "$dst")"
            run mv -- "$bak" "$dst"
        done <"$MANIFEST"
        if (( ! DRY )); then mv -- "$MANIFEST" "$MANIFEST.restored-$(date +%s)"; fi
    fi

    if is_done wacom-rule created && [[ -e $WACOM_RULE ]]; then
        need_sudo
        run "$AS_ROOT" rm -f -- "$WACOM_RULE"
        run "$AS_ROOT" udevadm control --reload
    fi
    if (( ! DRY )); then rm -rf -- "$SESSION" "$DONE_DIR"; fi
    ok "configs removed"
    note "left in place: packages, the $COPR COPR, fonts in $FONT_DIR, the power profile daemon"
    note "themes have their own removal: setup/sddm.sh --uninstall, setup/boot.sh --uninstall"
}

# ═══ main ═══════════════════════════════════════════════════════════════════

parse_args() {
    local a
    for a in "$@"; do
        case $a in
            --dry-run)       DRY=1 ;;
            -y|--yes)        YES=1 ;;
            --wacom)         WACOM=1 ;;
            --sddm)          SDDM=1 ;;
            --boot)          BOOT=1 ;;
            --lean)          LEAN=1 ;;
            --greetd)        GREETD=1 ;;
            --themes)        SDDM=1 BOOT=1 ;;
            --no-themes)     ASK_THEMES=0 ;;
            --skip-packages) PACKAGES=0 ;;
            --skip-fonts)    FONTS=0 ;;
            --restart)       RESTART=1 ;;
            --status)        MODE=status ;;
            --uninstall)     MODE=uninstall ;;
            -h|--help)       usage; exit 0 ;;
            *) echo "unknown option: $a (see --help)" >&2; exit 2 ;;
        esac
    done
}

# A resumed run starts from the saved options; flags given now are added.
resume_session() {
    [[ -f $SESSION ]] || return 0
    if (( RESTART )); then return 0; fi
    local new_greetd=$GREETD new_lean=$LEAN new_wacom=$WACOM new_sddm=$SDDM new_boot=$BOOT new_packages=$PACKAGES new_fonts=$FONTS
    load_session
    if (( new_lean ));  then LEAN=1; fi
    if (( new_greetd )); then GREETD=1; fi
    if (( new_wacom )); then WACOM=1; fi
    if (( new_sddm ));  then SDDM=1; fi
    if (( new_boot ));  then BOOT=1; fi
    if (( ! new_packages )); then PACKAGES=0; fi
    if (( ! new_fonts ));    then FONTS=0; fi
    echo "${C_B}Resuming the unfinished run.${C_0} (--restart starts over)"
}

# The themes change system files, so they are never installed without a yes.
# Not asked when resuming, when a theme flag was given, or with nobody to answer.
choose_themes() {
    (( ASK_THEMES && ! SDDM && ! BOOT && ! YES && ! DRY )) || return 0
    [[ -t 0 ]] || return 0
    echo "Optional themes (both need root):"
    if confirm "Install the login screen theme (SDDM)?"; then SDDM=1; fi
    if confirm "Install the boot themes (GRUB menu and splash; rebuilds the initramfs)?"; then BOOT=1; fi
}

set_signal_traps() {
    trap 'on_signal INT' INT
    trap 'on_signal TERM' TERM
    trap 'on_signal HUP' HUP
}

main() {
    parse_args "$@"
    (( EUID != 0 )) || die "run this as your own user, not with sudo (configs go into your home)"

    if [[ $MODE == status ]]; then show_status; return 0; fi

    trap 'on_error "$LINENO" "$BASH_COMMAND"' ERR
    trap on_exit EXIT
    set_signal_traps
    init_state

    if [[ $MODE == uninstall ]]; then uninstall; return 0; fi

    local resuming=0
    if [[ -f $SESSION ]] && (( ! RESTART )); then resuming=1; fi
    resume_session

    echo "${C_B}Horizon installer${C_0}: $REPO -> $HOME"
    (( ! DRY )) || echo "Dry run: nothing will be changed."
    # before preflight and the package step, which depend on the choice
    if (( ! resuming )); then choose_themes; fi
    preflight

    local steps=() i=0 s
    if (( PACKAGES )); then steps+=("packages:Packages"); fi
    if (( FONTS ));    then steps+=("fonts:Fonts"); fi
    steps+=("configs:Configs")
    if (( WACOM )); then steps+=("wacom:Wacom pad buttons"); fi
    if (( SDDM ));  then steps+=("sddm:Login theme"); fi
    if (( BOOT ));  then steps+=("boot:Boot themes"); fi
    if (( LEAN ));  then steps+=("lean:Lower resource use"); fi
    if (( GREETD )); then steps+=("greetd:Login (greetd)"); fi
    steps+=("verify:Services and checks")

    echo "Steps:"
    for s in "${steps[@]}"; do echo "    - ${s#*:}"; done
    confirm "Continue?" || return 0

    if (( RESTART && ! DRY )); then
        # keeps the backup manifest and the record of the udev rule we created
        rm -f -- "$SESSION" "$DONE_DIR/sddm" "$DONE_DIR/boot"
        if [[ -d $FONT_DIR ]]; then rm -f -- "$FONT_DIR"/*/.sha256; fi
    fi
    log "--- run started: $*"
    save_session

    for s in "${steps[@]}"; do
        i=$((i + 1))
        CURRENT_STEP=${s#*:}
        printf '\n%s==> [%d/%d] %s%s\n' "$C_B" "$i" "${#steps[@]}" "$CURRENT_STEP" "$C_0"
        log "==> $CURRENT_STEP"
        # called plainly: inside "if" or "||" bash would switch set -e off
        "step_${s%%:*}"
    done

    if (( ${#WARNINGS[@]} )); then
        printf '\n%d warning(s):\n' "${#WARNINGS[@]}"
        printf '    - %s\n' "${WARNINGS[@]}"
    fi
    if (( ${#FAILED[@]} )); then
        printf '\n%sNot finished.%s These failed:\n' "$C_R" "$C_0"
        printf '    - %s\n' "${FAILED[@]}"
        exit 1
    fi

    if (( ! DRY )); then rm -f -- "$SESSION"; fi
    SESSION_OPEN=0
    log "--- run finished"
    if (( DRY )); then printf '\nDry run complete.\n'; return 0; fi
    cat <<EOF

${C_G}Done.${C_0} Log: $LOG
Next: log out and pick "Hyprland" on the login screen.
Super+Return opens a terminal, Super+D the launcher.
zsh is set up; make it your shell with:  chsh -s /usr/bin/zsh

Set for the original machine; change them if yours differs:
    monitors     ~/.config/hypr/modules/monitors.lua  (eDP-1 + a Samsung 27")
    pen screen   ~/.config/hypr/modules/tablet.lua
    night light  ~/.config/hypr/scripts/nightlight.py (TZ, LAT, LON)
EOF
    if (( ! SDDM || ! BOOT )); then
        printf '\nNot installed in this run:\n'
        (( SDDM )) || echo "    login screen theme     ./install.sh --sddm"
        (( BOOT )) || echo "    GRUB and boot splash   ./install.sh --boot"
    fi
}

# Everything above only defines things, and bash reads this whole line before
# running it: a file that changes during the run (git pull) can't break it.
main "$@"; exit
