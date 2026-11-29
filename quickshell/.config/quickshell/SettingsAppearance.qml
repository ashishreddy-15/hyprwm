import QtQuick
import Quickshell
import Quickshell.Io

// Appearance: dark or light, GTK theme, icons, cursor and font. Every change
// applies at once through scripts/appearance.sh, which also lists the choices.
Item {
    id: root

    property var info: null          // the output of `appearance.sh get`
    property string error: ""
    property int tab: 0
    property var queue: []           // changes waiting for the one being applied

    readonly property string script: Theme.scripts + "appearance.sh"
    readonly property var tabs: [
        { label: "GTK theme", key: "gtk-theme",    value: "gtkTheme",    list: "gtkThemes",
          note: "The look of GTK apps. More themes appear here once installed." },
        { label: "Icons",     key: "icon-theme",   value: "iconTheme",   list: "iconThemes",
          note: "Icons in GTK apps. The bar and launcher keep Papirus-Dark." },
        { label: "Cursor",    key: "cursor-theme", value: "cursorTheme", list: "cursorThemes",
          note: "The mouse pointer. Some open apps need a restart.",
          sizeKey: "cursor-size", size: "cursorSize", step: 2, from: 16, to: 64, unit: "px" },
        { label: "Font",      key: "font",         value: "font",        list: "fonts",
          note: "Text in GTK apps. The shell keeps Maple Mono.",
          sizeKey: "font-size", size: "fontSize", step: 0.5, from: 8, to: 18, unit: "pt" },
    ]
    readonly property var current: tabs[tab]
    readonly property string hint: "↑↓ ↵ choose  ·  tab next  ·  ctrl ←→ size  ·  ctrl d dark"

    readonly property var choices: {
        if (!info) return [];
        const q = search.text.trim().toLowerCase();
        return info[current.list].filter(c => q === "" || c.toLowerCase().includes(q));
    }
    // start with the value in use selected and in view
    function reveal() {
        if (!info) return;
        const i = choices.indexOf(info[current.value]);
        list.currentIndex = Math.max(0, i);
        Qt.callLater(() => list.positionViewAtIndex(list.currentIndex, ListView.Center));
    }
    onTabChanged: { search.text = ""; reveal() }

    function takeFocus() { search.forceActiveFocus() }

    function set(key, value) {
        queue = queue.concat([[script, "set", key, String(value)]]);
        next();
    }
    function next() {
        if (apply.running || queue.length === 0) return;
        apply.command = queue[0];
        queue = queue.slice(1);
        apply.running = true;
    }
    function setSize(direction) {
        const t = current;
        if (!t.sizeKey || !info || apply.running) return;
        const v = Math.max(t.from, Math.min(t.to, info[t.size] + direction * t.step));
        if (v !== info[t.size]) set(t.sizeKey, v);
    }
    function toggleMode() { if (info) set("mode", info.mode === "dark" ? "light" : "dark") }

    function handleKey(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const k = event.key;
        if (k === Qt.Key_Tab) tab = (tab + 1) % tabs.length;
        else if (k === Qt.Key_Backtab) tab = (tab + tabs.length - 1) % tabs.length;
        else if (ctrl && k === Qt.Key_D) toggleMode();
        else if (ctrl && k === Qt.Key_Left) setSize(-1);
        else if (ctrl && k === Qt.Key_Right) setSize(1);
        else return false;
        return true;
    }

    Process {
        id: read
        running: true
        command: [root.script, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const first = root.info === null;
                    const keep = list.contentY;
                    const row = list.currentIndex;
                    root.info = JSON.parse(text);
                    if (first) root.reveal();
                    else { list.currentIndex = row; list.contentY = keep; }
                } catch (e) { root.error = "Couldn't read the appearance settings." }
            }
        }
    }
    Process {
        id: apply
        stderr: StdioCollector { id: applyError }
        onExited: code => {
            root.error = code === 0 ? "" : (applyError.text.trim() || "Couldn't apply the change.");
            if (root.queue.length > 0) root.next();
            else read.running = true;      // show what is really set now
        }
    }

    // ── heading and dark / light ──
    Text {
        id: heading
        text: "Appearance"
        font.family: Theme.font
        font.pixelSize: 18
        color: Theme.fg
    }
    Row {
        anchors.right: parent.right
        anchors.verticalCenter: heading.verticalCenter
        spacing: 6
        SettingsChip { text: "Dark";  current: !!root.info && root.info.mode === "dark";  onClicked: root.set("mode", "dark") }
        SettingsChip { text: "Light"; current: !!root.info && root.info.mode === "light"; onClicked: root.set("mode", "light") }
    }

    Row {
        id: tabRow
        anchors.top: heading.bottom
        anchors.topMargin: 20
        spacing: 6
        Repeater {
            model: root.tabs
            delegate: SettingsChip {
                required property var modelData
                required property int index
                text: modelData.label
                current: root.tab === index
                onClicked: { root.tab = index; search.forceActiveFocus() }
            }
        }
    }

    Text {
        id: note
        anchors { top: tabRow.bottom; topMargin: 12; left: parent.left; right: parent.right }
        text: root.error !== "" ? root.error : root.current.note
        wrapMode: Text.Wrap
        font.family: Theme.font
        font.pixelSize: 11
        color: root.error !== "" ? Theme.red : Theme.dim
    }

    // ── size (cursor and font) ──
    Row {
        id: sizeRow
        anchors { top: note.bottom; topMargin: visible ? 12 : 0 }
        visible: !!root.current.sizeKey
        height: visible ? 30 : 0
        spacing: 8
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Size"
            rightPadding: 6
            font.family: Theme.font
            font.pixelSize: 13
            color: Theme.muted
        }
        SettingsChip { text: "−"; onClicked: root.setSize(-1) }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 56
            horizontalAlignment: Text.AlignHCenter
            text: root.info && root.current.sizeKey ? root.info[root.current.size] + " " + root.current.unit : ""
            font.family: Theme.font
            font.pixelSize: 13
            color: Theme.fg
        }
        SettingsChip { text: "+"; onClicked: root.setSize(1) }
    }

    // ── search and choices ──
    Rectangle {
        id: searchBox
        anchors { top: sizeRow.bottom; topMargin: 12; left: parent.left; right: parent.right }
        height: 34
        radius: 6
        color: Theme.ground
        border.width: 1
        border.color: Theme.border

        TextInput {
            id: search
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            color: Theme.fg
            selectionColor: Theme.border
            font.family: Theme.font
            font.pixelSize: 13
            onTextEdited: list.currentIndex = 0
            Keys.onPressed: event => {
                const move = d => list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + d));
                const ctrl = event.modifiers & Qt.ControlModifier;
                // Ctrl+Up/Down belong to the sidebar
                if (!ctrl && event.key === Qt.Key_Down) move(1);
                else if (!ctrl && event.key === Qt.Key_Up) move(-1);
                else if (event.key === Qt.Key_PageDown) move(8);
                else if (event.key === Qt.Key_PageUp) move(-8);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (list.currentIndex >= 0 && list.currentIndex < root.choices.length)
                        root.set(root.current.key, root.choices[list.currentIndex]);
                }
                // these would otherwise be taken by the text field
                else if (!root.handleKey(event)) return;
                event.accepted = true;
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: search.text === ""
                text: "Search"
                font: search.font
                color: Theme.dim
            }
        }
    }

    ListView {
        id: list
        anchors { top: searchBox.bottom; topMargin: 8; bottom: parent.bottom; left: parent.left; right: parent.right }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.choices
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: Rectangle {
            id: choice
            required property string modelData
            required property int index
            readonly property bool inUse: !!root.info && root.info[root.current.value] === modelData
            width: list.width
            height: 32
            radius: 6
            color: ListView.isCurrentItem ? Theme.raised : mouse.containsMouse ? Theme.hover : "transparent"

            Text {
                x: 12
                width: parent.width - 100
                anchors.verticalCenter: parent.verticalCenter
                text: choice.modelData
                elide: Text.ElideRight
                // each font family is shown in itself
                font.family: root.current.key === "font" ? choice.modelData : Theme.font
                font.pixelSize: 13
                color: choice.inUse ? Theme.fg : Theme.muted
            }
            Text {
                visible: choice.inUse
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "in use"
                font.family: Theme.font
                font.pixelSize: 11
                color: Theme.accent
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { list.currentIndex = choice.index; root.set(root.current.key, choice.modelData) }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: root.info ? "Nothing matches" : "Loading…"
            font.family: Theme.font
            font.pixelSize: 13
            color: Theme.dim
        }
    }
}
