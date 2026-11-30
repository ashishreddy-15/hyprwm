//@ pragma UseQApplication
//@ pragma IconTheme Papirus-Dark
import QtQuick
import Quickshell
import Quickshell.Io

// Horizon shell for the Hyprland session (started by autostart.lua).
// Quickshell reloads this on save; `qs log` shows errors.
//
// Built: bar (glow island), notifications, OSD, launcher, power menu,
// window list, lock screen, polkit agent, battery warnings.
// Icons: Papirus-Dark for Quickshell only (GTK apps keep their own theme).
// Keys come in as Hyprland global shortcuts (Shortcuts.qml). The `qs ipc`
// targets are for scripts: shell, lock, osd, btprompt, status.
ShellRoot {
    // `qs ipc call shell reload` — edits to the stowed (symlinked) files are
    // not always picked up by Quickshell's file watcher, so reload explicitly.
    IpcHandler {
        target: "shell"
        // never while locked: a reload is the risky moment for the lock screen
        function reload(): void { if (!lock.locked) Quickshell.reload(true) }
    }

    Bar {}
    Notifications { id: notifications }
    Osd {}
    Launcher { id: launcher }
    PowerMenu { id: power }
    WindowList { id: windowList }
    KeyHelp { id: keyHelp }
    SettingsWindow { id: settings }
    BtPrompt {}
    Lock { id: lock }
    Polkit {}
    BatteryWarning {}
    Shortcuts { launcher: launcher; power: power; notifications: notifications; windowList: windowList; keyHelp: keyHelp; settings: settings }
}
