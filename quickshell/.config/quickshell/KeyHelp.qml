import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Keyboard shortcuts screen (Super+/), centred on the focused screen.
// Everything fits at once in three columns. Type to filter, Escape or a click
// outside closes. The list is written here: when you change a bind in
// ~/.config/hypr/modules/binds.lua, change it here too.
//
//   qs ipc call keys toggle
Scope {
    id: root

    property bool open: false
    property string query: ""

    readonly property var groups: [
        { title: "Apps", items: [
            ["Super+Return", "Terminal"],
            ["Super+Shift+Return", "Drop-down terminal"],
            ["Super+W", "Brave Origin"],
            ["Super+E", "Files (new window)"],
            ["Super+D", "App launcher"],
            ["Super+C", "Calculator"],
            ["Super+.", "Emoji"],
            ["Super+V", "Clipboard history"],
            ["Super+Ctrl+V", "Clear clipboard history"],
        ] },
        { title: "Windows", items: [
            ["Super+Q", "Close window"],
            ["Super+H J K L / arrows", "Move focus"],
            ["Super+Shift+H J K L / arrows", "Move window"],
            ["Super+Ctrl+H J K L / arrows", "Resize window"],
            ["Super+F", "Fullscreen"],
            ["Super+Shift+Space", "Float / tile"],
            ["Super+Space", "Focus tiled / floating"],
            ["Super+G", "Group windows as tabs"],
            ["Super+S", "Next tab"],
            ["Super+Shift+B", "Next window opens right"],
            ["Super+Shift+V", "Next window opens below"],
            ["Super+T", "Toggle split direction"],
            ["Super+left drag", "Move window with mouse"],
            ["Super+right drag", "Resize window with mouse"],
        ] },
        { title: "Workspaces and screens", items: [
            ["Super+1 … 0", "Go to workspace"],
            ["Super+Shift+1 … 0", "Send window to workspace"],
            ["Alt+Tab", "Switch window (hold Alt, Tab to step)"],
            ["Super+O", "Window list (type to filter)"],
            ["3-finger swipe", "Switch workspace"],
            ["Super+Tab", "Focus other monitor"],
            ["Super+Shift+Tab", "Send workspace to other monitor"],
            ["Super+-", "Show / hide scratchpad"],
            ["Super+Shift+-", "Send window to scratchpad"],
        ] },
        { title: "Shell", items: [
            ["Super+A", "Quick settings"],
            ["Super+/", "This shortcuts screen"],
            ["Super+B", "Show / hide the bar"],
            ["Super+Shift+F", "Focus mode"],
            ["Super+`", "Notification center"],
            ["Super+Shift+`", "Clear all notifications"],
            ["Super+Shift+N", "Do not disturb"],
            ["Super+N", "Night light"],
            ["Super+I", "Settings (Wi-Fi, Bluetooth, sound…)"],
            ["Super+Shift+A", "Settings: appearance"],
        ] },
        { title: "Session", items: [
            ["Super+Shift+Escape", "Lock"],
            ["Super+X", "Power menu"],
            ["Super+Shift+E", "Log out (no confirmation)"],
            ["Super+Shift+R", "Reload Hyprland config"],
            ["Super+Ctrl+R", "Restart Quickshell"],
        ] },
        { title: "Capture and media", items: [
            ["Print", "Screenshot: screen"],
            ["Alt+Print", "Screenshot: window"],
            ["Ctrl+Print", "Screenshot: area"],
            ["Shift+Print", "Record area (again to stop)"],
            ["Super+[ / ]", "Brightness down / up"],
            ["Volume and media keys", "Volume, mute, playback"],
        ] },
    ]

    // group titles in each column, top to bottom (balanced by number of rows)
    readonly property var layout: [
        ["Apps", "Shell"],
        ["Windows", "Session"],
        ["Workspaces and screens", "Capture and media"],
    ]
    readonly property int tallestRows: Math.max(...layout.map(titles =>
        groups.filter(g => titles.includes(g.title)).reduce((n, g) => n + g.items.length, 0)))

    // the groups of one column as a flat list of headings and rows, filtered
    function columnRows(titles, text) {
        const q = text.trim().toLowerCase();
        const out = [];
        for (const title of titles) {
            const g = groups.find(x => x.title === title);
            const hits = g.items.filter(i => !q || (i[0] + " " + i[1] + " " + g.title).toLowerCase().includes(q));
            if (hits.length === 0) continue;
            out.push({ heading: g.title });
            for (const i of hits) out.push({ keys: i[0], label: i[1] });
        }
        return out;
    }
    readonly property bool noMatch: layout.every(titles => columnRows(titles, query).length === 0)

    function show() { query = ""; open = true; Qt.callLater(() => keys.forceActiveFocus()) }
    function hide() { open = false }
    function toggle() { if (open) hide(); else show() }

    IpcHandler {
        target: "keys"
        function toggle(): void { root.toggle() }
    }

    PanelWindow {
        id: win

        screen: {
            const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
            for (const s of Quickshell.screens) if (s.name === name) return s;
            return Quickshell.screens[0];
        }
        readonly property bool laptop: screen && screen.name.startsWith("eDP")
        readonly property int fontSize: laptop ? 14 : 12
        readonly property int rowHeight: Math.round(fontSize * 2)
        readonly property int headingHeight: Math.round(rowHeight * 1.4)
        readonly property int columnWidth: Math.round(fontSize * 31)
        readonly property int columnGap: Math.round(fontSize * 3)
        // sized for the full list, so the panel doesn't jump while filtering
        // (no column has more than two headings)
        readonly property int bodyHeight: root.tallestRows * rowHeight + 2 * headingHeight

        // Mapped only while open or fading out (it is large, and rarely open).
        // No anchors: the compositor centres it.
        visible: root.open || panel.opacity > 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "horizon-keys"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: 3 * columnWidth + 2 * columnGap + 48
        implicitHeight: bodyHeight + Math.round(fontSize * 1.15 * 1.4) + 56
        mask: Region { item: root.open ? panel : null }
        color: "transparent"

        HyprlandFocusGrab {
            id: grab
            windows: [win]
            active: false
            onCleared: if (root.open) root.hide()
        }
        Timer { id: armGrab; interval: 60; onTriggered: grab.active = root.open }
        Connections {
            target: root
            function onOpenChanged() { if (root.open) armGrab.restart(); else grab.active = false }
        }

        Rectangle {
            id: panel
            anchors.fill: parent
            radius: 10
            color: Theme.alpha(Theme.surface, Theme.popupAlpha)
            border.color: Theme.border
            border.width: 1
            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }

            Item {
                id: keys
                focus: root.open
                Keys.onPressed: event => {
                    const k = event.key;
                    if (k === Qt.Key_Escape) root.hide();
                    else if (k === Qt.Key_Backspace) root.query = root.query.slice(0, -1);
                    else if (event.text.length === 1 && event.text >= " "
                             && !(event.modifiers & (Qt.ControlModifier | Qt.MetaModifier))) root.query += event.text;
                    else return;
                    event.accepted = true;
                }
            }

            Text {
                id: title
                x: 24
                y: 16
                text: "Keyboard shortcuts"
                font.family: Theme.font
                font.pixelSize: win.fontSize * 1.15
                color: Theme.fg
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 24
                anchors.baseline: title.baseline
                text: root.query ? root.query : "type to filter  ·  esc closes"
                font.family: Theme.font
                font.pixelSize: win.fontSize * 0.9
                color: root.query ? Theme.accent : Theme.dim
            }
            Rectangle {
                id: line
                x: 24
                width: parent.width - 48
                anchors.top: title.bottom
                anchors.topMargin: 12
                height: 1
                color: Theme.line
            }

            Row {
                id: columns
                x: 24
                anchors.top: line.bottom
                anchors.topMargin: 8
                height: win.bodyHeight
                spacing: win.columnGap

                Repeater {
                    model: root.layout

                    delegate: Column {
                        id: column
                        required property var modelData
                        width: win.columnWidth

                        Repeater {
                            model: root.columnRows(column.modelData, root.query)

                            delegate: Item {
                                required property var modelData
                                readonly property bool isHeading: modelData.heading !== undefined
                                width: column.width
                                height: isHeading ? win.headingHeight : win.rowHeight

                                Text {
                                    visible: parent.isHeading
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 4
                                    text: (parent.modelData.heading || "").toUpperCase()
                                    font.family: Theme.font
                                    font.pixelSize: win.fontSize * 0.8
                                    font.letterSpacing: 1.5
                                    color: Theme.accent
                                }
                                Text {
                                    visible: !parent.isHeading
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: parent.modelData.label || ""
                                    font.family: Theme.font
                                    font.pixelSize: win.fontSize
                                    color: Theme.muted
                                }
                                Text {
                                    visible: !parent.isHeading
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: parent.modelData.keys || ""
                                    font.family: Theme.font
                                    font.pixelSize: win.fontSize
                                    color: Theme.fg
                                }
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: columns
                visible: root.noMatch
                text: "No shortcut matches"
                font.family: Theme.font
                font.pixelSize: win.fontSize
                color: Theme.dim
            }
        }
    }
}
