import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

// Window list (Super+O): every open window, grouped by workspace, on the
// focused screen. Type to filter by app, title or workspace number.
//
//   ↑ ↓          choose            ↵ / click   go to that window
//   Delete       close it           Esc / Super+O / click outside   close
//
// Alt+Tab: hold Alt, Tab steps through the list (Shift+Tab back, both wrap),
// releasing Alt goes to the chosen window. The list sees the release itself
// (it has the keyboard while open); if Alt was let go before the list got
// the keyboard, it stays open with the choice made: Enter, or tap Alt.
//
// Both open on the window you used before this one, so Alt+Tab (or Super+O,
// Enter) switches back and forth. No live previews: it reads Hyprland's
// window list when it opens and draws text and icons only.
//
//   qs ipc call windows toggle
//   qs ipc call windows cycle 1     (what Alt+Tab does; -1 for Alt+Shift+Tab)
Scope {
    id: root

    property bool open: false
    property string query: ""
    property int selected: 0
    property int listHeight: 0           // fixed when it opens, so filtering doesn't resize it
    property bool switching: false       // opened by Alt+Tab: releasing Alt goes to the choice

    // ── data ──
    function appName(cls) {
        const e = cls ? DesktopEntries.heuristicLookup(cls) : null;
        return e && e.name ? e.name : (cls || "Window");
    }
    function wsLabel(ws) {
        if (!ws) return "Elsewhere";
        if (ws.name === "special:scratch") return "Scratchpad";
        if (ws.name === "special:dropdown") return "Drop-down terminal";
        if (ws.name && ws.name.startsWith("special:")) return ws.name.slice(8);
        return "Workspace " + ws.id;
    }
    function screenLabel(ws) {
        if (!ws || !ws.monitor || Hyprland.monitors.values.length < 2) return "";
        return ws.monitor.name.startsWith("eDP") ? "laptop" : "monitor";
    }

    // windows with what we need, grouped by workspace (special ones last),
    // in layout order inside a workspace
    readonly property var windows: {
        const out = [];
        for (const t of Hyprland.toplevels.values) {
            const ipc = t.lastIpcObject;
            if (!ipc || !ipc.at || ipc.mapped === false) continue;
            const ws = t.workspace;
            out.push({
                t: t,
                cls: ipc.class || "",
                app: appName(ipc.class),
                title: t.title || ipc.title || "",
                ws: ws,
                order: ws ? (ws.id > 0 ? ws.id : 1000 - ws.id) : 9999,
                x: ipc.at[0], y: ipc.at[1],
                recent: ipc.focusHistoryID === undefined ? 99 : ipc.focusHistoryID,
            });
        }
        return out.sort((a, b) => a.order - b.order || a.x - b.x || a.y - b.y);
    }

    // headings and windows as one list, filtered
    readonly property var rows: {
        const words = query.trim().toLowerCase().split(/\s+/).filter(w => w);
        const out = [];
        let last = null;
        for (const w of windows) {
            const hay = (w.app + " " + w.cls + " " + w.title + " " + wsLabel(w.ws)).toLowerCase();
            if (!words.every(q => hay.includes(q))) continue;
            if (w.ws !== last) {
                out.push({ heading: wsLabel(w.ws), screen: screenLabel(w.ws) });
                last = w.ws;
            }
            out.push(w);
        }
        return out;
    }
    readonly property var picks: rows.map((r, i) => r.heading === undefined ? i : -1).filter(i => i >= 0)

    function move(step) {
        if (picks.length === 0) return;
        const at = Math.max(0, picks.indexOf(selected));
        selected = picks[Math.max(0, Math.min(picks.length - 1, at + step))];
    }
    // Alt+Tab steps wrap around the ends
    function step(n) {
        if (picks.length === 0) return;
        const at = Math.max(0, picks.indexOf(selected));
        selected = picks[((at + n) % picks.length + picks.length) % picks.length];
    }
    // Alt+Tab: open on the previous window, or step while open
    function cycle(n) {
        if (!open) {
            show();
            switching = true;
            if (n < 0 && picks.length) selected = picks[picks.length - 1];
        } else step(n);
    }
    onRowsChanged: if (picks && picks.indexOf(selected) < 0) selected = picks.length ? picks[0] : 0

    // Hyprland wants "address:0x…"; don't depend on how the address is reported
    function addr(t) { const a = String(t.address || ""); return a.startsWith("0x") ? a : "0x" + a }

    function go(row) {
        if (!row || !row.t) return;
        hide();
        Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + addr(row.t) + "\" })");
    }
    function closeWindow(row) {
        if (!row || !row.t) return;
        Hyprland.dispatch("hl.dsp.window.close({ window = \"address:" + addr(row.t) + "\" })");
        refresh.restart();
    }
    Timer { id: refresh; interval: 200; onTriggered: Hyprland.refreshToplevels() }

    function show() {
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
        switching = false;
        query = "";
        // start on the window used before this one (Alt+Tab-like), else the first
        const prev = rows.findIndex(r => r.recent === 1);
        selected = prev >= 0 ? prev : (picks.length ? picks[0] : 0);
        listHeight = Math.min(rowsHeight(rows), maxListHeight);
        open = true;
        Qt.callLater(() => { input.forceActiveFocus(); list.positionViewAtIndex(selected, ListView.Contain) });
    }
    function hide() { open = false }
    function toggle() { if (open) hide(); else show() }

    IpcHandler {
        target: "windows"
        function toggle(): void { root.toggle() }
        function cycle(step: int): void { root.cycle(step) }
    }

    // ── sizes ──
    readonly property int fontSize: win.laptop ? 14 : 12
    readonly property int rowHeight: Math.round(fontSize * 2.5)
    readonly property int headingHeight: Math.round(fontSize * 2.2)
    readonly property int maxListHeight: Math.round((win.screen ? win.screen.height : 1080) * 0.6)
    function rowsHeight(list) {
        let h = 0;
        for (const r of list) h += r.heading !== undefined ? headingHeight : rowHeight;
        return Math.max(h, rowHeight * 2);
    }

    PanelWindow {
        id: win

        screen: {
            const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
            for (const s of Quickshell.screens) if (s.name === name) return s;
            return Quickshell.screens[0];
        }
        readonly property bool laptop: screen && screen.name.startsWith("eDP")

        // mapped only while open or fading out; no anchors: centred
        visible: root.open || panel.opacity > 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "horizon-windows"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: Math.round(root.fontSize * 46)
        implicitHeight: root.listHeight + Math.round(root.fontSize * 7.5)
        mask: Region { item: root.open ? panel : null }
        color: "transparent"

        // click outside closes (armed after opening, see Launcher.qml)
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
            Behavior on opacity { NumberAnimation { duration: root.open ? Theme.fast : 90 } }

            // ── search ──
            Item {
                id: head
                x: 16
                y: 12
                width: parent.width - 32
                height: Math.round(root.fontSize * 2.6)

                Text {
                    id: prompt
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Windows"
                    font.family: Theme.font
                    font.pixelSize: root.fontSize * 1.1
                    color: Theme.fg
                }
                TextInput {
                    id: input
                    anchors { left: prompt.right; leftMargin: 16; right: parent.right; verticalCenter: parent.verticalCenter }
                    clip: true
                    color: Theme.fg
                    selectionColor: Theme.border
                    font.family: Theme.font
                    font.pixelSize: root.fontSize
                    onTextChanged: root.query = text
                    Keys.onPressed: event => {
                        const k = event.key;
                        if (k === Qt.Key_Escape) root.hide();
                        else if (k === Qt.Key_Down || k === Qt.Key_Tab) root.move(1);
                        else if (k === Qt.Key_Up || k === Qt.Key_Backtab) root.move(-1);
                        else if (k === Qt.Key_PageDown) root.move(8);
                        else if (k === Qt.Key_PageUp) root.move(-8);
                        else if (k === Qt.Key_Return || k === Qt.Key_Enter) root.go(root.rows[root.selected]);
                        else if (k === Qt.Key_Delete) root.closeWindow(root.rows[root.selected]);
                        else return;
                        event.accepted = true;
                    }
                    // Alt+Tab: letting go of Alt goes to the chosen window
                    Keys.onReleased: event => {
                        if (root.switching && event.key === Qt.Key_Alt) {
                            root.go(root.rows[root.selected]);
                            event.accepted = true;
                        }
                    }
                    Text {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        visible: input.text === ""
                        text: root.switching ? "release Alt to go" : "type to filter"
                        font: input.font
                        color: Theme.dim
                    }
                    Connections {
                        target: root
                        function onOpenChanged() { if (root.open) input.text = "" }
                    }
                }
            }
            Rectangle { id: line; x: 16; width: parent.width - 32; anchors.top: head.bottom; anchors.topMargin: 6; height: 1; color: Theme.line }

            // ── windows ──
            ListView {
                id: list
                anchors { top: line.bottom; topMargin: 6; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10 }
                height: root.listHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.rows
                currentIndex: root.selected
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool isHeading: modelData.heading !== undefined
                    readonly property bool isSelected: !isHeading && root.selected === index
                    readonly property bool isFocused: !isHeading && modelData.recent === 0
                    width: list.width
                    height: isHeading ? root.headingHeight : root.rowHeight

                    // workspace heading
                    Text {
                        visible: row.isHeading
                        x: 8
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        text: (row.modelData.heading || "").toUpperCase()
                        font.family: Theme.font
                        font.pixelSize: root.fontSize * 0.75
                        font.letterSpacing: 1.5
                        color: Theme.accent
                    }
                    Text {
                        visible: row.isHeading && !!row.modelData.screen
                        anchors { right: parent.right; rightMargin: 8; bottom: parent.bottom; bottomMargin: 4 }
                        text: row.modelData.screen || ""
                        font.family: Theme.font
                        font.pixelSize: root.fontSize * 0.75
                        color: Theme.dim
                    }

                    // window
                    Rectangle {
                        visible: !row.isHeading
                        anchors.fill: parent
                        radius: 6
                        color: row.isSelected ? Theme.raised : mouse.containsMouse ? Theme.hover : "transparent"
                    }
                    Rectangle {      // the horizon line under the chosen one
                        visible: row.isSelected
                        x: 38
                        width: Math.min(parent.width * 0.4, 160)
                        anchors.bottom: parent.bottom
                        height: 1
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Theme.alpha(Theme.accent, 0) }
                            GradientStop { position: 0.5; color: Theme.accent }
                            GradientStop { position: 1.0; color: Theme.alpha(Theme.accent, 0) }
                        }
                    }
                    IconImage {
                        visible: !row.isHeading
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: Math.round(root.fontSize * 1.4)
                        source: row.isHeading ? "" : Quickshell.iconPath(row.modelData.cls, "application-x-executable")
                        opacity: row.isSelected ? 1 : 0.75
                    }
                    Text {
                        id: appText
                        visible: !row.isHeading
                        x: 38
                        width: Math.round(root.fontSize * 11)
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.app || ""
                        elide: Text.ElideRight
                        font.family: Theme.font
                        font.pixelSize: root.fontSize
                        color: row.isSelected ? Theme.fg : Theme.muted
                    }
                    Text {
                        visible: !row.isHeading
                        anchors { left: appText.right; leftMargin: 12; right: focusDot.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        text: row.modelData.title || ""
                        elide: Text.ElideRight
                        font.family: Theme.font
                        font.pixelSize: root.fontSize
                        color: row.isSelected ? Theme.fg : Theme.dim
                    }
                    // the window that has focus now
                    Rectangle {
                        id: focusDot
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        width: row.isFocused ? 6 : 0
                        height: 6
                        radius: 3
                        visible: row.isFocused
                        color: Theme.accent
                    }
                    MouseArea {
                        id: mouse
                        enabled: !row.isHeading
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        // middle-click closes the window, like a browser tab
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton) root.closeWindow(row.modelData);
                            else root.go(row.modelData);
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.picks.length === 0
                    text: root.windows.length === 0 ? "No open windows" : "Nothing matches"
                    font.family: Theme.font
                    font.pixelSize: root.fontSize
                    color: Theme.dim
                }
            }

            Text {
                anchors { left: parent.left; leftMargin: 18; bottom: parent.bottom; bottomMargin: 10 }
                text: root.switching ? "tab next   shift+tab back   release alt to go   esc"
                                     : "↑↓ choose   ↵ go   del close window   esc"
                font.family: Theme.font
                font.pixelSize: root.fontSize * 0.8
                color: Theme.dim
            }
        }
    }
}
