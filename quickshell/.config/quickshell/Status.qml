pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Session state the bar shows, plus the OSD request channel.
// Modes are polled every 2 s (cheap: one pgrep + one file test).
Singleton {
    id: root

    property bool recording: false   // wf-recorder running (Shift+Print)
    property bool keepAwake: false   // hypridle without timeouts (keep-awake.sh)
    property bool nightLight: false  // hyprsunset running (Super+N)
    property bool dnd: false         // notifications paused (Super+Shift+N)
    property bool barShown: true     // Super+B hides / shows the bar on every screen
    property bool focusMode: false   // Super+Shift+F: dnd + hidden bar + dimmed inactive windows
    property int notifCount: 0           // undismissed notifications in NotificationCenter
    property bool notifHasCritical: false
    property bool notifCenterOpen: false

    // OSD requests: Osd.qml listens to these
    signal level(string label, int value, bool muted)
    signal message(string text)

    // requests between panels (Quick settings asks for Settings or the power
    // menu; Super+A asks the bar on the focused screen for Quick settings)
    signal settingsRequested(string section)
    signal powerRequested()
    signal quickRequested(string screen)
    signal notifToggleRequested(string screen)

    function toggleKeepAwake() {
        Quickshell.execDetached([Theme.scripts + "keep-awake.sh", "toggle"]);
        repoll.restart();
    }

    // Focus mode: no notifications, no bar, and windows without focus dimmed.
    // Remembers what was on before and restores exactly that on exit.
    property bool _prevDnd: false
    property bool _prevBar: true
    // quiet: no OSD message (Quick settings shows the change on its tile)
    function toggleFocus(quiet) {
        if (!focusMode) {
            _prevDnd = dnd; _prevBar = barShown;
            dnd = true; barShown = false; focusMode = true;
            Quickshell.execDetached(["hyprctl", "eval", "hl.config({ decoration = { dim_inactive = true, dim_strength = 0.3 } })"]);
            if (!quiet) message("FOCUS  ON");
        } else {
            dnd = _prevDnd; barShown = _prevBar; focusMode = false;
            Quickshell.execDetached(["hyprctl", "eval", "hl.config({ decoration = { dim_inactive = false } })"]);
            if (!quiet) message("FOCUS  OFF");
        }
    }

    function toggleDnd(quiet) {
        dnd = !dnd;
        if (!quiet) message(dnd ? "DO NOT DISTURB  ON" : "DO NOT DISTURB  OFF");
    }

    function refresh() { if (!poll.running) poll.running = true }

    Process {
        id: poll
        command: ["sh", "-c",
            "pgrep -xu \"$USER\" wf-recorder >/dev/null && echo rec;" +
            "[ -e \"$XDG_RUNTIME_DIR/hypr-keep-awake\" ] && echo awake;" +
            "pgrep -xu \"$USER\" hyprsunset >/dev/null && echo night; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text;
                root.recording = t.indexOf("rec") >= 0;
                root.keepAwake = t.indexOf("awake") >= 0;
                root.nightLight = t.indexOf("night") >= 0;
            }
        }
    }

    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
    Timer { id: repoll; interval: 350; onTriggered: root.refresh() }
}
