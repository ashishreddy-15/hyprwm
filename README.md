# hyprwm — Horizon

Hyprland + Quickshell session built from the dusk horizon wallpaper.
The palette lives in `quickshell/.config/quickshell/Theme.qml` and
`hypr/.config/hypr/modules/palette.lua` (plus `sky #06587a` for gradients).

The same scene runs from the power button to the desktop: the GRUB menu, the
disk passphrase at boot (Plymouth), the login, the desktop, and the lock
screen all use the photo, Maple Mono and the horizon line.

![Empty workspace: the dusk wallpaper, a notification top right, and the launcher rising out of the bar island](docs/screenshot.png)

Colour appears only where your attention is: the focused window's border
fades from accent to the photo's deep blue, a thin "horizon line" marks the
active workspace, the selected row in a menu and a notification's remaining
time, and amber means a mode is on (REC, AWAKE, DND, PERF). Everything else
stays grey, including app icons until you select them.

![Two tiled windows: nvim with the look config, a terminal with the repo tree](docs/screenshot-work.png)

## What's in it

**Bar (glow island).** One island per screen, centred at the top.
- Left: that screen's workspaces, with a dot per window and the horizon line
  under the active one. A soft glow on the island's top edge drifts after it.
  Next to them, the focused window as
  `App  title`, capped so it never reaches the clock. On an empty workspace,
  or on the screen that doesn't have focus, a quiet system glance: `cpu 56°  mem 5.2 GB  updates 13` (temperature turns
  amber from 85°; updates come from dnf's cache, click to upgrade in a terminal).
- Centre: date and time. Click for a month calendar.
- Right: modes only while they're on (REC, AWAKE, DND, PERF in amber, SAVER
  in grey), volume and battery meters, the sliders button for Quick settings,
  a notification bell with the unread count (click for the notification
  center, right-click for do not disturb), and a `···` tray drawer. The meters'
  sky-to-accent gradient spans the whole track, so the colour itself shows
  the level. Scroll the volume to change it, click it to mute. Its label reads BT while the output is a Bluetooth device. The battery
  reads BAT, CHR or AC, glows softly while charging, and a single sweep of
  light runs along it when the charger is plugged in or out.
  Quickshell warns at 15% and 5% while discharging (from UPower). The REC and
  AWAKE flags aren't polled: the scripts tell the bar when they change.
- Click the sliders button (or the battery, or press `Super+A`) for **Quick
  settings**.

**Quick settings** (`Super+A`). The switches you use often, so you don't need
to remember a key for each: Wi-Fi, Bluetooth, night light, do not disturb, keep
awake and focus mode as tiles (each tile shows its own key, so you learn them
as you go; `›` on Wi-Fi and Bluetooth opens their Settings page), power mode
(saver, balanced, performance), volume and laptop / monitor brightness
sliders, the battery's time left and power draw, and buttons for Settings, lock
and the power menu. It reads its state when it opens (`scripts/quick.sh`) and
polls nothing while closed. Keys: arrows and Enter, `1` `2` `3` power mode.

How the pieces fit: the **bar** shows what's on (REC, AWAKE, DND, PERF; click
one to change it), **Quick settings** switches things in one click,
**Settings** (`Super+I`) is for choices that need a list (networks, devices,
themes), and `Super+/` lists every key.

**Launcher** (`Super+Space` or `Super+D`). Apps, a calculator (`=` or `Super+C`, qalc), emoji
(`:` or `Super+.`, types into the focused window), and clipboard history
(`Super+V`, cliphist; `Shift+Delete` removes an entry). Pressing the same key
again closes it.

**Settings** (`Super+I`). A floating window with a sidebar, from
`~/Projects/dotfiles`. **Wi-Fi**: on / off, networks, join (a new password goes
to `nmcli` through a pipe), forget. **Bluetooth**: on / off, connect, pair,
remove; the pairing agent (`scripts/bt-agent.py`, `horizon-bt-agent.service`)
runs only while that page is open, and asks in a prompt (`BtPrompt.qml`).
**Sound**: output and microphone volume, mute, devices. A page is loaded only
while it shows, so nothing scans or runs while Settings is closed. **Appearance**
(`Super+Shift+A` opens it directly): dark or light, GTK theme, icons, cursor and
font, applied at once by `scripts/appearance.sh`. **About**: the system, memory,
disk and swap use, software versions, hardware, battery health and displays
(`scripts/sysinfo.py`); *Copy details* leaves out the user and host name.

**Notifications.** Quickshell is the notification server in this session.
Popups top right, newest first, with a shrinking horizon line for time left
(hover pauses it); critical ones stay and turn red. Same-tag notifications
(brightness, recording, night light) replace each other. `` Super+` `` or the
bar's bell icon opens the notification center: everything not yet dismissed,
grouped by app, with per-item and per-app dismiss, clear all, and a
do-not-disturb switch.

**Window list** (`Super+O`). Every open window, grouped by workspace, with
its app's icon and name and the window title; the dot marks the one with focus.
Type to filter (app, title or workspace), arrows and Enter to go there, Delete
or a middle click to close a window. It opens on the window you used before,
so `Super+O` then Enter switches back and forth. No live previews: it reads
Hyprland's window list when it opens.

**Alt+Tab** opens the same list: hold Alt and tap Tab to step down (Shift+Tab
up; both wrap), let go of Alt to switch. A quick Alt+Tab switches to the
window you used before. If you let go of Alt before the list appears, it
stays open with your choice: press Enter or tap Alt.

**Lock screen** (`Super+Shift+Escape`, and after 5 idle minutes or before
sleep). Quickshell's own, in the same style: the clock in the sky above the
mountain, the password as dots over the horizon line (red after a wrong one),
battery at the bottom. `scripts/lock.sh` locks and returns only once the lock
is confirmed; if Quickshell can't lock, **hyprlock locks instead**
(`hypr/hyprlock.conf` is that fallback's look). If Quickshell crashes while
locked, Hyprland stays locked, the restart loop brings it back and it locks
again; config reloads are refused while locked. If you're ever stuck on a red
screen: Ctrl+Alt+F3, log in, then
`hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("hyprlock")'`.

**Polkit prompt.** Quickshell is the polkit agent: the password prompt for
system actions (pkexec, installing software, power settings) is a card over
the dimmed, blurred desktop, with polkit's own message, the user to
authenticate as (click to switch when there are several), the password on the
horizon line (red and a small shake after a wrong one, CAPS LOCK in amber),
and "details" for the polkit action id. Escape cancels. If Quickshell can't
register as the agent, it starts hyprpolkitagent instead. Try it with
`pkexec true`, which does nothing even when authorized. Long messages stop at
five lines; the full text is under "details".

![The polkit prompt: a dark card over the blurred wallpaper, with polkit's message, the user name, and the password field on the horizon line](docs/screenshot-polkit.jpg)

**Also:** volume and brightness OSD below the bar, power menu that asks before
logging out, rebooting or shutting down, tray menus drawn in the same style
(not Qt's default), and Papirus-Dark icons for Quickshell only.

## Motion

Everything that moves runs on near-critically damped springs (ζ ≈ 0.9):
light glides and settles, it doesn't bounce. Hyprland's curves
(`modules/look.lua`) and Quickshell's (`Theme.springs`, integrated per frame
by `Spring.qml`) use the same stiffness, damping and mass, so windows and
panels move alike.

The values were tuned from frame-by-frame screen recordings (wf-recorder at
60 Hz, every frame measured):
- Workspaces drift 20% and cross-fade instead of sliding the full width;
  a 1920 px slide in ~0.3 s jumps 200–400 px per frame and reads as a jerk.
- New windows fade in fast, so the bright horizon band doesn't flash through.
- Panels are mapped only while open or fading out, and fade in ahead of
  their rise. Keeping them mapped while closed opened them a frame sooner but
  held ~250 MB of graphics memory (the old overview and ambient screen were
  full-screen), so memory won.
- Keys reach Quickshell through Hyprland's global shortcuts
  (`Shortcuts.qml`), not by starting `qs ipc` per key press.

## Keys

| Keys | |
| :--- | :--- |
| `Super+/` | keyboard shortcuts screen (type to filter) |
| `Super+Return` · `Super+Shift+Return` | terminal (foot) · drop-down terminal |
| `Super+W` · `Super+E` | Zen Browser · Nautilus (new window) |
| `Super+B` | show / hide the bar |
| `Super+Shift+F` | focus mode: do not disturb, bar hidden, windows without focus dimmed; again to restore exactly what was on before |
| `Alt+Tab` · `Super+O` | switch window (hold Alt, Tab to step, release) · window list (type to filter, Enter to go, Delete to close) |
| `Super+Space` / `Super+D` · `Super+C` · `Super+.` · `Super+V` | launcher: apps · calculator · emoji · clipboard |
| `Super+X` | power menu (log out, reboot, shut down ask to confirm) |
| `Super+Ctrl+R` · `Super+Shift+R` | restart Quickshell (also in the power menu) · reload the Hyprland config |
| `Super+Shift+Escape` | lock |
| `Super+Q` | close window |
| `Super+H/J/K/L` (or arrows) | focus; `+Shift` move, `+Ctrl` resize |
| `Super+1…0` · `Super+Shift+1…0` | go to workspace · send window there (stay) |
| `Super+Tab` · `Super+Shift+Tab` | other monitor · send workspace there |
| `Super+F` · `Super+Shift+Space` | fullscreen · float |
| `Super+G` · `Super+S` | window group (tabs) · next tab |
| `Super+Shift+B` · `Super+Shift+V` · `Super+T` | next window opens right · below · toggle split |
| `Super+-` · `Super+Shift+-` | scratchpad show · send |
| `` Super+` `` · `` Super+Shift+` `` · `Super+Shift+N` | notification center · clear all · do not disturb |
| `Super+N` | night light: warm in the evening and day in the morning at the fixed times in `hyprsunset.conf`; press to flip it until the next scheduled switch |
| `Super+I` · `Super+Shift+A` | settings (appearance, about) · settings on Appearance |
| `Super+[` · `Super+]` | brightness (laptop panel or DDC monitor, whichever is focused) |
| `Print` · `Alt+Print` · `Ctrl+Print` · `Shift+Print` | screenshot screen · window · area · record area |
| `Super+A` · click the clock | quick settings · calendar |

Monitors: workspaces 1–5 live on the external Samsung, 6–10 on the laptop,
and move back when a screen returns. Closing the lid turns the laptop panel
off only while another screen is connected.

## Install

On Fedora (not Atomic), from the cloned repo, as your own user:

```sh
./install.sh --dry-run   # what would happen
./install.sh             # packages, Maple Mono, stow, checks
```

`--lean` turns off unused services (see "Lower resource use").
The installer asks whether to add the boot themes (GRUB and Plymouth). To
choose up front, use `--boot`. With `--yes`, they are installed only if you name
it. See `./install.sh --help`. Zen Browser (`Super+W`)
isn't installed by the script.

- **If it stops** (error, Ctrl+C, power cut), run `./install.sh` again. It keeps
  the same options, checks what is already in place and does the rest.
  `--status` shows an unfinished run; `--restart` forgets the saved progress.
- **Your files:** anything in the way is moved to `~/.horizon-backup/`.
  `./install.sh --uninstall` unlinks the configs and puts those files back
  (packages and fonts stay).
- **Log:** `~/.local/state/horizon-install/install.log` has the installer's own
  steps and commands; dnf keeps its own log in `/var/log/dnf5.log`.
- The Maple Mono downloads are checked against SHA-256 hashes pinned in the
  script. The Hyprland COPR is third-party and limited to the Hyprland packages.

The sections below describe the same steps by hand.

## Packages (stow, target `~`)

| Package      | Installs to             | What |
| :----------- | :---------------------- | :--- |
| `hypr`       | `~/.config/hypr`        | `hyprland.lua` (Lua config, Hyprland 0.57+) split into `modules/`, hypridle, hyprlock (the lock screen's fallback), scripts, the wallpaper (drawn by swaybg, which uses ~150 MB less than drawing it in Quickshell) |
| `quickshell` | `~/.config/quickshell`  | bar, notifications, OSD, launcher, power menu, quick settings, settings, calendar, tray menus, lock screen, polkit prompt |
| `systemd`    | `~/.config/systemd/user` | `hyprland-session.target` (needed for xdg-desktop-portal), drop-ins keeping kanshi and the accessibility bus (at-spi) out of Hyprland, and the on-demand Bluetooth pairing agent |
| `foot`       | `~/.config/foot`        | the terminal, in server mode: `foot-server.socket` starts one server on the first window, and every window is a `footclient` (a few MB each) |
| `zsh`        | `~/.zshenv`, `~/.config/zsh` | the shell: plain zsh, no framework (a terminal starts in a few ms): a prompt with the git branch, time taken and exit code that starts no programs, history shared between terminals, fzf (Ctrl+R, Ctrl+T, Alt+C), zoxide (`z`), autosuggestions and syntax highlighting from Fedora, your aliases. It also sets foot's window title to the folder or the running command. `chsh -s /usr/bin/zsh` makes it your shell |
| `fastfetch`  | `~/.config/fastfetch`   | `fastfetch`: the wallpaper's horizon (stars, the volcano, the blue band over the amber glow) drawn in the terminal's colours, then the system in the bar's style: grey lowercase labels, meters before their numbers (accent, amber from 70%, red from 90%), Hyprland, Quickshell, the displays, login, terminal font and the Appearance theme. Not started by zsh, so terminals stay fast |

```sh
cd ~/hyprwm && stow hypr foot quickshell systemd zsh fastfetch
systemctl --user enable foot-server.socket
```

After adding a new file to a package, run `stow -R <package>` so it gets
linked too. `setup/` isn't stowed: it holds the installers for the login
(`setup/greetd.sh`) and the boot screens (`setup/boot.sh`), which need sudo.

## System packages

Hyprland is no longer in Fedora's repos; it comes from the `sdegler/hyprland`
COPR, limited to the Hyprland stack so it can't replace Fedora's waybar:

```sh
sudo dnf copr enable sdegler/hyprland
sudo dnf config-manager setopt "copr:copr.fedorainfracloud.org:sdegler:hyprland.includepkgs=hypr*,aquamarine*,xdg-desktop-portal-hyprland*,glaze*"
sudo dnf install hyprland hyprlock hypridle hyprpolkitagent hyprsunset \
  xdg-desktop-portal-hyprland quickshell foot qt6-qt5compat qt6-qtmultimedia \
  papirus-icon-theme-dark
```

hyprpolkitagent is only the fallback now (Quickshell is the polkit agent), and
hyprlock is the lock screen's fallback. For the boot screens:
`plymouth-plugin-script` (Fedora repo) and `python3-pillow` to build them.

Also needed: grim, slurp, wl-clipboard,
cliphist, brightnessctl, ddcutil, playerctl, wf-recorder, jq, libnotify,
network-manager-applet, qalculate (qalc), wtype, tuned-ppd (or
power-profiles-daemon after `setup/lean.sh`).

`quickshell/.config/quickshell/data/emoji.tsv` was generated once from
rofimoji's emoji CSVs (Unicode CLDR names), so the launcher doesn't need rofimoji.

## doas, with sudo as the fallback

`setup/doas.sh` sets up **doas** (OpenDoas): a small program with a one-line
config (`setup/doas/doas.conf`: wheel members, your own password, remembered
for 5 minutes in a terminal). Once `/etc/doas.conf` exists, the repo's scripts,
the bar's upgrade button and the zsh aliases (`din`, `dup`, `drm`) use doas.
sudo stays installed and is used when doas isn't set up, so it's there if
doas ever stops working.

```sh
setup/doas.sh            # install doas and its config (uses sudo this once)
setup/doas.sh --check    # doas true: does it work for you?
setup/doas.sh --undo     # the package's own doas.conf back
```

## Login (greetd)

`setup/greetd.sh` (or `./install.sh --greetd`) replaces SDDM with **greetd +
tuigreet**: a plain text login on tty1 with the clock; type your user and
password, F3 picks the session, and it remembers the last
user and their session. The console font becomes Terminus 12x24 (`ter-v24n`
in `/etc/vconsole.conf`), instead of the default 8x16 that is tiny on these
screens. SDDM stays in memory for the whole session (~40 MB); greetd stays at
~3 MB and tuigreet exits once you're logged in.

```sh
setup/greetd.sh --dry-run   # what would change
setup/greetd.sh --test      # the greeter on tty8, before switching (don't log in there)
setup/greetd.sh             # install and switch (doas); from the next login
setup/greetd.sh --undo      # back to SDDM
```

If the login doesn't come up after a reboot: Ctrl+Alt+F3, log in on the text
console, run `~/hyprwm/setup/greetd.sh --undo`, and reboot.

## Boot screens (GRUB and Plymouth)

`setup/boot.sh` installs the screens before the login, in the same scene:
- **GRUB menu:** the photo, the menu on the ground below the horizon, the
  chosen entry white with the horizon line under it, and a countdown line that
  shrinks (any key stops it).
- **Plymouth splash:** the photo fades up from black. The disk passphrase is
  dots over the horizon line, red after a wrong one, CAPS LOCK in amber. Once
  the disk opens, a point of light runs along the photo's horizon while the
  system starts. Shutdown and restart run the light back and darken the photo.

![The GRUB menu: the dusk photo, boot entries on the ground below the horizon, the first one white with the horizon line under it, and the countdown line below](docs/screenshot-grub.jpg)

```sh
sudo dnf install plymouth-plugin-script   # Fedora repo
setup/boot.sh --dry-run        # what would change
setup/boot.sh --preview-grub   # the GRUB menu in a QEMU window (needs qemu-system-x86-core, edk2-ovmf)
setup/boot.sh --test           # the splash, from a text console (Ctrl+Alt+F3)
setup/boot.sh                  # install both (sudo); --only grub|plymouth for one
setup/boot.sh --uninstall      # back to the text menu and "bgrt"
```

The GRUB theme goes in `/boot/grub2/themes/horizon`, switched on by
`/boot/grub2/custom.cfg`, which Fedora's grub.cfg already loads. grub2-mkconfig
is never run, so the boot entries (Windows included) stay as they are. The
splash rebuilds the initramfs (`plymouth-set-default-theme -R`). Every word on
the splash is drawn into a PNG at build time (`setup/boot/build.py`), so it
doesn't need fonts during early boot.

Before installing, the script takes a snapper snapshot of `/` ("before
Horizon boot themes") and, since `/boot` is a separate partition outside the
snapshot, keeps the running kernel's initramfs as
`/boot/initramfs-<version>.img.pre-horizon`. `--preview-grub` boots Fedora's
own GRUB in QEMU; without `qemu-ui-gtk` it saves screenshots instead of
opening a window.

If boot goes wrong: a broken GRUB theme falls back to the text menu, and a
broken splash falls back to a text passphrase prompt (Esc shows it at any
time). Last resort: in GRUB press `e`, delete `rhgb quiet`, `Ctrl+X`, then
`setup/boot.sh --uninstall`.

## Lower resource use

`setup/lean.sh` (or `./install.sh --lean`) takes the resource savings from
`~/Projects/dotfiles` that are safe on this laptop:

- turns off system services nothing here uses, each only after a check
  (Stratis, homed, ModemManager, rsyslog, smartd, mcelog, irqbalance, cron,
  at, avahi): about 80 MB of resident memory, and fewer idle wake-ups
- replaces the resident ALSA mixer daemon with Fedora's one-shot restore
- power modes from power-profiles-daemon (~4 MB) instead of tuned +
  tuned-ppd (two Python daemons, ~42 MB); the bar and Quick settings work the
  same, and the current mode is kept
- kernel tuning for zram swap and idle power (`setup/lean/90-horizon-lean.conf`;
  turns off the hard-lockup detector) and Wi-Fi power saving

```sh
setup/lean.sh --dry-run   # what would change
setup/lean.sh             # apply (sudo), no reboot needed
setup/lean.sh --undo      # turn back on only what it turned off
```

Left on on purpose: `dnf-makecache.timer` (the bar's update count reads its
cache), kmscon on the text consoles (the recovery path above) and plocate's
daily index. Avahi goes too, so network printers and `.local` names aren't
found by themselves.

## Checking changes

```sh
Hyprland --verify-config                 # Lua config errors, without reloading
hyprctl configerrors                     # inside a running session
qs ipc call shell reload                 # reload Quickshell (edits to stowed files aren't always noticed)
qs ipc show                              # IPC targets for scripts (osd, lock, btprompt, shell, status)
qs ipc call status refresh               # re-read the bar's mode flags (REC, AWAKE); scripts call this when they change one
hyprctl globalshortcuts                  # the quickshell:* shortcuts the keys use
```

If the bar or a panel gets into a bad state, `Super+Ctrl+R` (or "Restart shell"
in the power menu) restarts Quickshell (`scripts/qs-restart.sh`). It is a
Hyprland bind, so it works even when Quickshell is stuck; it does nothing while
the lock screen is up. If the launcher, power menu or notification keys stop
responding, Quickshell isn't running: press `Super+Ctrl+R`.
