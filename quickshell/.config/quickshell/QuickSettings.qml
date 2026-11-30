import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland

// Quick settings: the things you switch often, one click away, so you don't
// have to remember a key for each. Drops out of the bar under the island's
// right end. Open it with the sliders button or the battery in the bar, or
// Super+A.
//   tiles     Wi-Fi, Bluetooth, night light, do not disturb, keep awake,
//             focus mode; each shows its own key, so you learn them as you go
//   power     saver / balanced / performance (tuned-ppd)
//   sliders   volume, laptop and monitor brightness
//   buttons   Settings, lock, power menu
// State is read when it opens (scripts/quick.sh), never polled while closed.
// Keys: arrows move between tiles, Enter switches, 1 2 3 power mode, Esc closes.
PanelWindow {
    id: qs

    required property var bar
    property bool open: false
    property int selected: 0
    property bool usingKeys: false   // the selection shows only once you use the keyboard
    property var info: ({})          // quick.sh state
    property int monitorLevel: -1    // external monitor brightness, -1 = none / unknown

    readonly property int fontSize: bar.fontSize
    readonly property string script: Theme.scripts + "quick.sh"

    // ── tiles ──
    // tone: accent for connections, amber for modes (amber = a mode is on)
    readonly property var tiles: [
        { id: "wifi",  label: "Wi-Fi",          keys: "",          tone: Theme.accent, more: "wifi",
          on: !!info.wifi, detail: !info.wifi ? "off" : info.wifiName || "not connected" },
        { id: "bt",    label: "Bluetooth",      keys: "",          tone: Theme.accent, more: "bluetooth",
          on: !!info.bluetooth, detail: info.btBlocked ? "blocked" : !info.bluetooth ? "off"
              : info.btDevices > 1 ? info.btDevices + " devices" : info.btDevice || "on" },
        { id: "night", label: "Night light",    keys: "Super N",   tone: Theme.amber,
          on: !!info.nightLight, detail: info.nightLight ? "warm" : "off" },
        { id: "dnd",   label: "Do not disturb", keys: "Super ⇧ N", tone: Theme.amber,
          on: Status.dnd, detail: Status.dnd ? "on" : "off" },
        { id: "awake", label: "Keep awake",     keys: "",          tone: Theme.amber,
          on: Status.keepAwake, detail: Status.keepAwake ? "no auto-lock" : "off" },
        { id: "focus", label: "Focus mode",     keys: "Super ⇧ F", tone: Theme.amber,
          on: Status.focusMode, detail: Status.focusMode ? "on" : "off" },
    ]
    readonly property int columns: 3

    function toggle(id) {
        if (id === "wifi") run(["wifi", info.wifi ? "off" : "on"], { wifi: !info.wifi });
        else if (id === "bt") run(["bluetooth", info.bluetooth ? "off" : "on"], { bluetooth: !info.bluetooth });
        else if (id === "night") {
            // nightlight.sh: warm / day until hyprsunset's next scheduled switch
            Quickshell.execDetached([Theme.scripts + "nightlight.sh", "toggle"]);
            setInfo({ nightLight: !info.nightLight });
            refreshSoon.restart();
        }
        else if (id === "dnd") Status.toggleDnd(true);
        else if (id === "awake") Status.toggleKeepAwake();
        else if (id === "focus") Status.toggleFocus(true);
    }
    // show the new state at once, then read the real one
    function setInfo(change) { info = Object.assign({}, info, change) }
    function run(args, guess) {
        setInfo(guess);
        Quickshell.execDetached([script].concat(args));
        refreshSoon.restart();
    }
    function more(section) { open = false; Status.settingsRequested(section) }

    // ── power profiles ──
    readonly property var profiles: [
        { key: "1", label: "Saver",       value: PowerProfile.PowerSaver },
        { key: "2", label: "Balanced",    value: PowerProfile.Balanced },
        { key: "3", label: "Performance", value: PowerProfile.Performance },
    ].filter(p => p.value !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)

    // ── battery line: "43%  ·  2 h 10 min left  ·  7.8 W" ──
    readonly property var battery: UPower.displayDevice
    function duration(s) {
        if (!s || s <= 0) return "";
        const h = Math.floor(s / 3600), m = Math.round((s % 3600) / 60);
        return h > 0 ? h + " h " + m + " min" : m + " min";
    }
    readonly property string batteryLine: {
        const b = battery;
        if (!b || !b.isLaptopBattery) return "";
        const parts = [Math.round(b.percentage > 1 ? b.percentage : b.percentage * 100) + "%"];
        if (UPower.onBattery && b.timeToEmpty > 0) parts.push(duration(b.timeToEmpty) + " left");
        else if (!UPower.onBattery && b.timeToFull > 0) parts.push(duration(b.timeToFull) + " to full");
        if (b.changeRate > 0) parts.push(b.changeRate.toFixed(1) + " W");
        return parts.join("  ·  ");
    }

    // ── reading the state (only while open) ──
    Process {
        id: readState
        command: [qs.script, "state"]
        stdout: StdioCollector { onStreamFinished: { try { qs.info = JSON.parse(text) } catch (e) {} } }
    }
    Process {
        id: readMonitor
        command: [qs.script, "monitor"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const m = JSON.parse(text); qs.monitorLevel = m.monitor === undefined ? -1 : m.monitor } catch (e) {}
            }
        }
    }
    Timer { id: refreshSoon; interval: 900; onTriggered: if (qs.open && !readState.running) readState.running = true }

    // brightness: the laptop follows the drag; DDC is slow, so the monitor is
    // set once you stop moving for a moment
    property int monitorWanted: -1
    Timer {
        id: monitorSet
        interval: 250
        onTriggered: Quickshell.execDetached([qs.script, "brightness", "monitor", String(qs.monitorWanted)])
    }

    onOpenChanged: if (open) {
        selected = 0;
        usingKeys = false;
        readState.running = true;
        if (!readMonitor.running) readMonitor.running = true;
        drop.from(-20);
        Qt.callLater(() => keys.forceActiveFocus());
    }

    screen: bar.screen
    // Mapped only while open or fading out: a mapped surface keeps its buffers
    // in graphics memory even when invisible. (A frame slower to open.)
    visible: qs.open || panel.opacity > 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "horizon-quick"
    // Exclusive while open: opened with Super+A, it must take the keys itself
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors.top: true
    anchors.right: true
    // right edge lines up with the island's; 20 px of room to drop through
    margins.right: Math.round((bar.screen.width - bar.implicitWidth) / 2)
    margins.top: bar.islandHeight + 4 - 10
    implicitWidth: Math.round(fontSize * 38)
    implicitHeight: panel.implicitHeight + 20
    mask: Region { item: qs.open ? panel : null }
    color: "transparent"

    // Click outside closes (armed after opening, see Launcher.qml). The bar
    // isn't part of the grab: with it, Hyprland gives the keys to the bar.
    // So a click on the bar's button first closes the panel here, and
    // toggleFromBar() mustn't open it again straight after.
    property real closedByGrab: 0
    HyprlandFocusGrab {
        id: grab
        windows: [qs]
        active: false
        onCleared: if (qs.open) { qs.open = false; qs.closedByGrab = Date.now() }
    }
    function toggleFromBar() {
        if (!open && Date.now() - closedByGrab < 300) return;
        open = !open;
    }
    Timer { id: armGrab; interval: 60; onTriggered: grab.active = qs.open }
    Connections {
        target: qs
        function onOpenChanged() { if (qs.open) armGrab.restart(); else grab.active = false }
    }

    Rectangle {
        id: panel
        y: 20
        width: parent.width
        implicitHeight: body.implicitHeight + 28
        radius: 10
        color: Theme.alpha(Theme.surface, Theme.popupAlpha)
        border.color: Theme.border
        border.width: 1

        Spring { id: drop; preset: Theme.springs.rise; to: 0 }
        transform: Translate { y: drop.value }
        opacity: qs.open ? Math.min(1, 2 * (1 + drop.value / 20)) : (warmedUp ? 0 : 0.01)
        Behavior on opacity { enabled: !qs.open; NumberAnimation { duration: 90 } }
        // drawn once, invisibly, after startup so the first open has no hitch
        property bool warmedUp: false
        Timer { running: true; interval: 1000; onTriggered: panel.warmedUp = true }

        Item {
            id: keys
            focus: qs.open
            Keys.onPressed: event => {
                const k = event.key, n = qs.tiles.length;
                if (k !== Qt.Key_Escape) qs.usingKeys = true;
                if (k === Qt.Key_Escape) qs.open = false;
                else if (k === Qt.Key_Right || k === Qt.Key_Tab) qs.selected = (qs.selected + 1) % n;
                else if (k === Qt.Key_Left || k === Qt.Key_Backtab) qs.selected = (qs.selected + n - 1) % n;
                else if (k === Qt.Key_Down) qs.selected = Math.min(n - 1, qs.selected + qs.columns);
                else if (k === Qt.Key_Up) qs.selected = Math.max(0, qs.selected - qs.columns);
                else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) qs.toggle(qs.tiles[qs.selected].id);
                else {
                    const p = qs.profiles.find(p => p.key === event.text);
                    if (p) PowerProfiles.profile = p.value; else return;
                }
                event.accepted = true;
            }
        }

        Column {
            id: body
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 14

            // ── tiles ──
            Grid {
                id: grid
                columns: qs.columns
                spacing: 8
                readonly property real cell: (width - spacing * (columns - 1)) / columns
                width: parent.width

                Repeater {
                    model: qs.tiles
                    delegate: Rectangle {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property bool on: modelData.on
                        readonly property bool isSelected: qs.usingKeys && qs.selected === index
                        width: grid.cell
                        height: Math.round(qs.fontSize * 4.6)
                        radius: 8
                        color: on ? Theme.alpha(modelData.tone, 0.14) : mouse.containsMouse ? Theme.hover : Theme.ground
                        border.width: 1
                        border.color: tile.isSelected ? Theme.fg : on ? modelData.tone : Theme.border

                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { qs.selected = tile.index; qs.toggle(tile.modelData.id) }
                        }
                        Column {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 20 - (tile.modelData.more ? 14 : 0)
                            spacing: 3
                            Text {
                                width: parent.width
                                text: tile.modelData.label
                                elide: Text.ElideRight
                                font.family: Theme.font
                                font.pixelSize: qs.fontSize
                                color: tile.on ? Theme.fg : Theme.muted
                            }
                            Text {
                                width: parent.width
                                text: tile.modelData.detail
                                elide: Text.ElideRight
                                font.family: Theme.font
                                font.pixelSize: qs.fontSize * 0.8
                                color: tile.on ? tile.modelData.tone : Theme.dim
                            }
                            // its key, so the panel teaches the shortcut
                            Text {
                                visible: tile.modelData.keys !== ""
                                text: tile.modelData.keys
                                font.family: Theme.font
                                font.pixelSize: qs.fontSize * 0.72
                                color: Theme.dim
                            }
                        }
                        // Wi-Fi and Bluetooth: › opens their Settings page
                        Text {
                            visible: !!tile.modelData.more
                            anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                            width: 18
                            height: parent.height
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "›"
                            font.family: Theme.font
                            font.pixelSize: qs.fontSize * 1.4
                            color: moreMouse.containsMouse ? Theme.fg : Theme.dim
                            MouseArea {
                                id: moreMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: qs.more(tile.modelData.more)
                            }
                        }
                    }
                }
            }

            // ── power mode ──
            Column {
                width: parent.width
                spacing: 6
                Label { text: "POWER MODE"; heading: true }
                Row {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: qs.profiles
                        delegate: Rectangle {
                            id: mode
                            required property var modelData
                            readonly property bool on: PowerProfiles.profile === modelData.value
                            // Performance draws more power: amber, like PERF in the bar
                            readonly property color tone: modelData.value === PowerProfile.Performance ? Theme.amber : Theme.accent
                            width: (parent.width - 6 * (qs.profiles.length - 1)) / qs.profiles.length
                            height: Math.round(qs.fontSize * 2.4)
                            radius: 6
                            color: on ? Theme.alpha(tone, 0.14) : modeMouse.containsMouse ? Theme.hover : "transparent"
                            border.width: 1
                            border.color: on ? tone : Theme.border
                            Text {
                                anchors.centerIn: parent
                                text: mode.modelData.label
                                font.family: Theme.font
                                font.pixelSize: qs.fontSize * 0.9
                                color: mode.on ? Theme.fg : Theme.muted
                            }
                            Text {
                                anchors { right: parent.right; rightMargin: 6; top: parent.top; topMargin: 3 }
                                text: mode.modelData.key
                                font.family: Theme.font
                                font.pixelSize: qs.fontSize * 0.65
                                color: Theme.dim
                            }
                            MouseArea {
                                id: modeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: PowerProfiles.profile = mode.modelData.value
                            }
                        }
                    }
                }
            }

            // ── sliders ──
            Column {
                width: parent.width
                spacing: 4
                SliderRow {
                    label: "Volume"
                    visible: !!qs.bar.sink && !!qs.bar.sink.audio
                    value: qs.bar.sink && qs.bar.sink.audio && isFinite(qs.bar.sink.audio.volume) ? qs.bar.sink.audio.volume : 0
                    muted: !!qs.bar.sink && !!qs.bar.sink.audio && qs.bar.sink.audio.muted
                    onMoved: v => { if (qs.bar.sink && qs.bar.sink.audio) qs.bar.sink.audio.volume = v }
                }
                SliderRow {
                    id: laptopSlider
                    label: "Laptop"
                    visible: qs.info.laptop !== undefined && qs.info.laptop !== null
                    value: (qs.info.laptop || 0) / 100
                    onMoved: v => {
                        const pct = Math.max(1, Math.round(v * 100));
                        qs.setInfo({ laptop: pct });
                        Quickshell.execDetached([qs.script, "brightness", "laptop", String(pct)]);
                    }
                }
                SliderRow {
                    label: "Monitor"
                    visible: qs.monitorLevel >= 0
                    value: qs.monitorLevel / 100
                    onMoved: v => {
                        qs.monitorLevel = Math.round(v * 100);
                        qs.monitorWanted = qs.monitorLevel;
                        monitorSet.restart();
                    }
                }
            }

            // ── battery and buttons ──
            Item {
                width: parent.width
                height: Math.round(qs.fontSize * 2.4)
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qs.batteryLine
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Button { text: "Settings"; onClicked: qs.more("") }
                    Button { text: "Lock"; onClicked: { qs.open = false; Quickshell.execDetached(["loginctl", "lock-session"]) } }
                    Button { text: "Power"; onClicked: { qs.open = false; Status.powerRequested() } }
                }
            }
        }
    }

    component Label: Text {
        property bool heading: false
        font.family: Theme.font
        font.pixelSize: heading ? qs.fontSize * 0.72 : qs.fontSize * 0.8
        font.letterSpacing: heading ? 1.5 : 0
        color: Theme.dim
    }

    component SliderRow: Item {
        id: sr
        property string label
        property real value: 0
        property bool muted: false
        signal moved(real v)
        width: parent ? parent.width : 0
        height: visible ? Math.round(qs.fontSize * 2.3) : 0
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: qs.fontSize * 6
            text: sr.label
            font.family: Theme.font
            font.pixelSize: qs.fontSize * 0.9
            color: Theme.muted
        }
        SettingsSlider {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: parent.width - qs.fontSize * 6.5
            value: sr.value
            muted: sr.muted
            onMoved: v => sr.moved(v)
        }
    }

    component Button: Rectangle {
        id: btn
        property string text
        signal clicked()
        width: btnLabel.implicitWidth + 18
        height: Math.round(qs.fontSize * 2.2)
        radius: 6
        color: btnMouse.containsMouse ? Theme.hover : "transparent"
        border.width: 1
        border.color: Theme.border
        Text {
            id: btnLabel
            anchors.centerIn: parent
            text: btn.text
            font.family: Theme.font
            font.pixelSize: qs.fontSize * 0.85
            color: btnMouse.containsMouse ? Theme.fg : Theme.muted
        }
        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }
}
