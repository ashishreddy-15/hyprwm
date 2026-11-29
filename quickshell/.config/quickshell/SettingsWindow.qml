import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Settings (Super+I): an ordinary floating window with a sidebar, so it can sit
// beside other windows while you try a change. Hyprland floats and centres it
// by title (rules.lua). A section is loaded only while it is showing, so
// nothing (Wi-Fi scans, Bluetooth discovery, the pairing agent) runs while
// Settings is closed or on another section.
//
//   Super+I          open / close
//   Super+Shift+A    open on Appearance
//   Ctrl+Up / Down   change section
//   Esc, Super+Q     close
//
//   qs ipc call settings toggle
//   qs ipc call settings open <section>
//
// To add a section: write SettingsXyz.qml and add a line to `sections`. The
// page may define handleKey(event) -> bool and a `hint` string for the footer.
Scope {
    id: root

    property bool open: false
    property int index: 0

    readonly property var sections: [
        { id: "wifi",       label: "Wi-Fi",      file: "SettingsWifi.qml" },
        { id: "bluetooth",  label: "Bluetooth",  file: "SettingsBluetooth.qml" },
        { id: "sound",      label: "Sound",      file: "SettingsSound.qml" },
        { id: "appearance", label: "Appearance", file: "SettingsAppearance.qml" },
        { id: "about",      label: "About",      file: "SettingsAbout.qml" },
    ]

    function show(section) {
        const i = sections.findIndex(s => s.id === section);
        if (i >= 0) index = i;
        if (open) {
            // already open, maybe on another workspace: bring it here
            Hyprland.dispatch('hl.dsp.focus({ window = "title:^Horizon Settings$" })');
        } else open = true;
    }
    function toggle() { if (open) open = false; else show("") }
    function go(step) { index = (index + step + sections.length) % sections.length }

    Connections {
        target: Status
        function onSettingsRequested(section) { root.show(section) }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle() }
        function open(section: string): void { root.show(section) }
        function close(): void { root.open = false }
    }

    LazyLoader {
        active: root.open

        FloatingWindow {
            id: win

            title: "Horizon Settings"
            visible: true
            // closed by the compositor (Super+Q): keep the state in step
            onVisibleChanged: if (!visible) root.open = false
            implicitWidth: 900
            implicitHeight: 640
            minimumSize: Qt.size(760, 520)
            color: Theme.surface

            readonly property int fontSize: 13

            Item {
                id: card
                anchors.fill: parent
                focus: true

                // keys a page doesn't use come up to here
                Keys.onPressed: event => {
                    const ctrl = event.modifiers & Qt.ControlModifier;
                    if (event.key === Qt.Key_Escape) root.open = false;
                    else if (ctrl && event.key === Qt.Key_Down) root.go(1);
                    else if (ctrl && event.key === Qt.Key_Up) root.go(-1);
                    else if (!(page.item && page.item.handleKey && page.item.handleKey(event))) return;
                    event.accepted = true;
                }

                // ── sidebar ──
                Rectangle {
                    id: sidebar
                    width: 190
                    height: parent.height
                    color: Theme.ground

                    Column {
                        x: 12
                        y: 20
                        width: parent.width - 24
                        spacing: 4

                        Text {
                            text: "Settings"
                            leftPadding: 10
                            bottomPadding: 16
                            font.family: Theme.font
                            font.pixelSize: win.fontSize * 1.3
                            color: Theme.fg
                        }

                        Repeater {
                            model: root.sections

                            delegate: Rectangle {
                                id: entry
                                required property var modelData
                                required property int index
                                readonly property bool current: root.index === index
                                width: parent.width
                                height: 36
                                radius: 6
                                color: current ? Theme.raised : area.containsMouse ? Theme.hover : "transparent"

                                Text {
                                    x: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: entry.modelData.label
                                    font.family: Theme.font
                                    font.pixelSize: win.fontSize
                                    color: entry.current ? Theme.fg : Theme.muted
                                }
                                // the horizon line marks the current section
                                Rectangle {
                                    visible: entry.current
                                    x: 10
                                    width: parent.width * 0.6
                                    anchors.bottom: parent.bottom
                                    height: 1
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: Theme.accent }
                                        GradientStop { position: 1.0; color: Theme.alpha(Theme.accent, 0) }
                                    }
                                }
                                MouseArea {
                                    id: area
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.index = entry.index
                                }
                            }
                        }
                    }
                }
                Rectangle { x: sidebar.width; width: 1; height: parent.height; color: Theme.border }

                // ── the chosen section ──
                Loader {
                    id: page
                    anchors {
                        left: sidebar.right; right: parent.right; top: parent.top; bottom: footer.top
                        leftMargin: 29; rightMargin: 28; topMargin: 20; bottomMargin: 10
                    }
                    source: root.sections[root.index].file
                    onLoaded: {
                        if (item.takeFocus) item.takeFocus(); else card.forceActiveFocus();
                    }
                }

                Text {
                    id: footer
                    anchors { left: page.left; right: page.right; bottom: parent.bottom; bottomMargin: 12 }
                    text: [(page.item && page.item.hint) || "", "ctrl ↑↓ section", "esc close"]
                          .filter(s => s !== "").join("  ·  ")
                    elide: Text.ElideRight
                    font.family: Theme.font
                    font.pixelSize: win.fontSize * 0.85
                    color: Theme.dim
                }
            }
        }
    }
}
