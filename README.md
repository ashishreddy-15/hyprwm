# Horizon

A Hyprland desktop for Fedora, built around a single dusk-horizon wallpaper.
Quickshell provides the bar, launcher, notifications, settings and lock screen,
and the same look carries through GRUB, the boot splash, the login and the
terminal.

![Desktop: the launcher and Quick settings open over the dusk wallpaper, below the bar](docs/screenshot.png)

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Packages](#packages)
- [Key bindings](#key-bindings)
- [Optional setup](#optional-setup)
- [Development](#development)
- [Troubleshooting](#troubleshooting)
- [License](#license)

## Features

- **Bar**: workspaces, the focused window, clock and calendar, volume and battery
  meters, active modes (recording, keep awake, do not disturb, power mode),
  notifications and the system tray.
- **Launcher**: apps, calculator, emoji picker and clipboard history.
- **Quick settings**: Wi-Fi, Bluetooth, night light, do not disturb, focus mode,
  power mode, volume and brightness.
- **Settings**: Wi-Fi, Bluetooth, sound, appearance (theme, icons, cursor, font)
  and system information.
- **Notifications**: popups and a notification center with do not disturb.
- **Window switcher**: `Alt+Tab` and a searchable window list.
- **Lock screen and polkit prompt** drawn by Quickshell, with hyprlock and
  hyprpolkitagent as fallbacks.
- **Themed boot and login** (optional): GRUB, Plymouth and a greetd text login.
- **Configs for the tools around it**: foot, zsh, fastfetch and Neovim.
- **Light on resources**: panels load only when opened, and system stats refresh
  only while they are on screen.

![Two tiled windows: fastfetch in foot, and Neovim with the Horizon colorscheme](docs/screenshot-work.png)

![The polkit password prompt over the blurred desktop](docs/screenshot-polkit.jpg)

## Requirements

- Fedora Workstation (not an Atomic variant)
- Hyprland 0.57 or later (Lua config), from the
  [`sdegler/hyprland`](https://copr.fedorainfracloud.org/coprs/sdegler/hyprland/) COPR
- Quickshell, foot and GNU Stow

The installer adds all of these. Zen Browser (`Super+W`) is not installed by it.

## Installation

Clone the repository to `~/hyprwm` and run the installer as your own user:

```sh
git clone https://github.com/ashishreddy-15/hyprwm.git ~/hyprwm
cd ~/hyprwm
./install.sh --dry-run   # preview the changes
./install.sh             # install packages and fonts, link the configs, verify
```

| Option | Description |
| :--- | :--- |
| `--dry-run` | Show what would be done without changing anything |
| `-y`, `--yes` | Don't ask for confirmation |
| `--boot` | Also install the GRUB and Plymouth themes |
| `--greetd` | Replace SDDM with greetd (text login) |
| `--lean` | Turn off unused system services |
| `--skip-packages` | Leave dnf and the COPR alone |
| `--skip-fonts` | Don't download Maple Mono |
| `--status` | Show the progress of an unfinished run |
| `--restart` | Forget saved progress and run every step again |
| `--uninstall` | Unlink the configs and restore backed-up files |

- **Resumable:** if the installer stops, run it again. It continues from where
  it left off, with the same options.
- **Backups:** existing files in the way are moved to `~/.horizon-backup/`, and
  `--uninstall` restores them. Packages and fonts are left installed.
- **Log:** `~/.local/state/horizon-install/install.log`.
- **Verified downloads:** the Maple Mono fonts are checked against pinned
  SHA-256 hashes.

### Manual installation

```sh
# Hyprland stack from the COPR, limited to Hyprland packages
sudo dnf copr enable sdegler/hyprland
sudo dnf config-manager setopt "copr:copr.fedorainfracloud.org:sdegler:hyprland.includepkgs=hypr*,aquamarine*,xdg-desktop-portal-hyprland*,glaze*"
sudo dnf install hyprland hyprlock hypridle hyprpolkitagent hyprsunset \
  xdg-desktop-portal-hyprland quickshell foot qt6-qt5compat qt6-qtmultimedia \
  papirus-icon-theme-dark stow

# Link the configs and start the terminal server
cd ~/hyprwm && stow hypr foot quickshell systemd zsh fastfetch nvim
systemctl --user enable foot-server.socket
```

The scripts also need grim, slurp, wl-clipboard, cliphist, brightnessctl,
ddcutil, playerctl, wf-recorder, jq, libnotify, network-manager-applet,
qalculate, wtype and tuned-ppd. `package_list` in `install.sh` has the full list.

## Packages

Each top-level directory is a [GNU Stow](https://www.gnu.org/software/stow/)
package linked into `~`.

| Package | Target | Contents |
| :--- | :--- | :--- |
| `hypr` | `~/.config/hypr` | Hyprland config (`hyprland.lua` + `modules/`), hypridle, hyprlock, hyprsunset, scripts, wallpaper |
| `quickshell` | `~/.config/quickshell` | Bar, launcher, notifications, OSD, quick settings, settings, lock screen, polkit prompt |
| `systemd` | `~/.config/systemd/user` | `hyprland-session.target`, service drop-ins, Bluetooth pairing agent |
| `foot` | `~/.config/foot` | Terminal, run in server mode (`foot-server.socket`) |
| `zsh` | `~/.zshenv`, `~/.config/zsh` | Shell config with no framework: prompt, history, fzf, zoxide, plugins, aliases |
| `fastfetch` | `~/.config/fastfetch` | System info with the horizon artwork |
| `nvim` | `~/.config/nvim` | Neovim config. See [its README](nvim/.config/nvim/README.md) |

`setup/` is not stowed. It holds the optional system-level installers described
below.

After adding or removing a file in a package, run `stow -R <package>` to update
its links.

### Java and Maven

Neovim's Java support uses Java and Maven from [SDKMAN](https://sdkman.io).
The `zsh` package already adds them to `PATH` and sets `JAVA_HOME`, so install
SDKMAN without letting it edit your shell files:

```sh
curl -s "https://get.sdkman.io?rcupdate=false" | bash
exec zsh
sdk install java
sdk install maven
```

## Key bindings

`Super+/` shows every shortcut on screen.

**Apps**

| Keys | Action |
| :--- | :--- |
| `Super+Return` / `Super+Shift+Return` | Terminal / drop-down terminal |
| `Super+Space` or `Super+D` | Launcher |
| `Super+C` / `Super+.` / `Super+V` | Calculator / emoji / clipboard history |
| `Super+W` / `Super+E` | Browser / file manager |

**Windows**

| Keys | Action |
| :--- | :--- |
| `Super+Q` | Close window |
| `Super+H/J/K/L` or arrows | Focus (`+Shift` move, `+Ctrl` resize) |
| `Super+F` / `Super+Shift+Space` | Fullscreen / toggle floating |
| `Super+G` / `Super+S` | Toggle group (tabs) / next tab |
| `Super+T` | Toggle split |
| `Super+Shift+B` / `Super+Shift+V` | Open next window right / below |
| `Alt+Tab` / `Super+O` | Switch window / window list |

**Workspaces and monitors**

| Keys | Action |
| :--- | :--- |
| `Super+1…0` / `Super+Shift+1…0` | Go to workspace / send window there |
| `Super+Tab` / `Super+Shift+Tab` | Focus other monitor / move workspace there |
| `Super+-` / `Super+Shift+-` | Show scratchpad / send window to it |

Workspaces 1–5 are on the external monitor and 6–10 on the laptop.

**System**

| Keys | Action |
| :--- | :--- |
| `Super+A` / `Super+I` | Quick settings / settings |
| `Super+Shift+A` | Appearance settings |
| `` Super+` `` / `` Super+Shift+` `` | Notification center / clear notifications |
| `Super+Shift+N` / `Super+Shift+F` | Do not disturb / focus mode |
| `Super+N` | Night light |
| `Super+[` / `Super+]` | Brightness down / up |
| `Super+B` | Show / hide the bar |
| `Print` / `Alt+Print` / `Ctrl+Print` | Screenshot: screen / window / area |
| `Shift+Print` | Record an area |
| `Super+Shift+Escape` | Lock |
| `Super+X` | Power menu |
| `Super+Shift+R` / `Super+Ctrl+R` | Reload Hyprland / restart Quickshell |

## Optional setup

These scripts change system files and use `doas` or `sudo`. Each one supports
`--dry-run` and can be undone.

### doas

Use [OpenDoas](https://github.com/Duncaen/OpenDoas) instead of sudo for the
repo's scripts and aliases. sudo stays installed as a fallback.

```sh
setup/doas.sh            # install doas and its config
setup/doas.sh --check    # test that it works
setup/doas.sh --undo     # restore the package's default config
```

### Login (greetd)

Replace SDDM with greetd and tuigreet, a text login that uses about 40 MB less
memory during the session.

```sh
setup/greetd.sh --dry-run   # preview the changes
setup/greetd.sh --test      # try the greeter on tty8 first
setup/greetd.sh             # install and switch (applies from the next login)
setup/greetd.sh --undo      # back to SDDM
```

### Boot themes (GRUB and Plymouth)

Theme the GRUB menu and the boot splash, including the disk passphrase prompt.

```sh
sudo dnf install plymouth-plugin-script
setup/boot.sh --dry-run        # preview the changes
setup/boot.sh --preview-grub   # show the GRUB menu in QEMU
setup/boot.sh                  # install both (--only grub|plymouth for one)
setup/boot.sh --uninstall      # restore the defaults
```

Before installing, the script takes a snapper snapshot and keeps a copy of the
current initramfs. It does not run `grub2-mkconfig`, so boot entries are left as
they are.

![GRUB menu with the Horizon theme](docs/screenshot-grub.jpg)

### Lower resource use

Turn off system services that nothing in this setup uses (about 80 MB of
memory), switch to power-profiles-daemon, and tune zram and idle power.

```sh
setup/lean.sh --dry-run   # preview the changes
setup/lean.sh             # apply (no reboot needed)
setup/lean.sh --undo      # turn back on only what it turned off
```

## Development

```sh
Hyprland --verify-config        # check the Hyprland config without reloading
hyprctl configerrors            # config errors in the running session
qs ipc call shell reload        # reload Quickshell
qs ipc show                     # list Quickshell IPC targets
hyprctl globalshortcuts         # list the shortcuts Quickshell registers
```

The colour palette is defined in `quickshell/.config/quickshell/Theme.qml` and
`hypr/.config/hypr/modules/palette.lua`. Keep the two in sync.

## Troubleshooting

| Problem | Fix |
| :--- | :--- |
| Bar or launcher stops responding | `Super+Ctrl+R` restarts Quickshell. It works even when Quickshell is stuck. |
| Stuck on a red lock screen | Switch to a text console (`Ctrl+Alt+F3`), log in, run `hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("hyprlock")'` |
| Login screen doesn't appear after greetd | `Ctrl+Alt+F3`, log in, run `~/hyprwm/setup/greetd.sh --undo`, reboot |
| System doesn't boot after the boot themes | In GRUB press `e`, remove `rhgb quiet`, boot with `Ctrl+X`, then run `setup/boot.sh --uninstall` |
| Installer interrupted | Run `./install.sh` again |

## License

Released under the [MIT License](LICENSE).
