import QtQuick
import Quickshell
import Quickshell.Hyprland

// Keys handled inside Quickshell through Hyprland's global-shortcuts protocol.
// Bound in ~/.config/hypr/modules/binds.lua as hl.dsp.global("quickshell:<name>").
// Unlike `qs ipc call ...`, no process is started per key press, so panels
// open on the next frame. (The `qs ipc` targets remain for scripts.)
Scope {
    id: root
    required property var launcher
    required property var power
    required property var notifications
    required property var windowList
    required property var keyHelp
    required property var settings

    GlobalShortcut { name: "launcher";      description: "Launcher: apps";             onPressed: root.launcher.toggle() }
    GlobalShortcut { name: "clipboard";     description: "Launcher: clipboard history"; onPressed: root.launcher.toggleMode("clipboard") }
    GlobalShortcut { name: "calc";          description: "Launcher: calculator";       onPressed: root.launcher.toggleMode("calc") }
    GlobalShortcut { name: "emoji";         description: "Launcher: emoji";            onPressed: root.launcher.toggleMode("emoji") }
    GlobalShortcut { name: "power";         description: "Power menu";                 onPressed: root.power.toggle() }
    GlobalShortcut { name: "notif-history"; description: "Notification center"; onPressed: root.notifications.toggleCenter() }
    GlobalShortcut { name: "notif-clear";   description: "Dismiss all notifications";  onPressed: root.notifications.clearAll() }
    GlobalShortcut { name: "settings";      description: "Settings";                   onPressed: root.settings.toggle() }
    GlobalShortcut { name: "appearance";    description: "Settings: appearance";       onPressed: root.settings.show("appearance") }
    GlobalShortcut { name: "quick";         description: "Quick settings";             onPressed: Status.quickRequested(Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "") }
    GlobalShortcut { name: "keys";          description: "Keyboard shortcuts";         onPressed: root.keyHelp.toggle() }
    GlobalShortcut { name: "windows-next";  description: "Window switcher: next";     onPressed: root.windowList.cycle(1) }
    GlobalShortcut { name: "windows-prev";  description: "Window switcher: previous"; onPressed: root.windowList.cycle(-1) }
    GlobalShortcut { name: "windows";       description: "Window list";               onPressed: root.windowList.toggle() }
    GlobalShortcut { name: "bar";           description: "Show / hide the bar";       onPressed: Status.barShown = !Status.barShown }
    GlobalShortcut { name: "focus";         description: "Focus mode";                 onPressed: Status.toggleFocus() }
    GlobalShortcut { name: "dnd";           description: "Do not disturb on/off";      onPressed: Status.toggleDnd() }
}
