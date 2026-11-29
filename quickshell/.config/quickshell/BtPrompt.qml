import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Bluetooth pairing prompt: BlueZ's questions while a device pairs, put to
// you. The agent (scripts/bt-agent.py) shows it with
//   qs ipc call btprompt ask <id> <kind> <device> <value>
// and waits; the answer goes back over the session bus. Nothing is accepted
// without Enter or a click. Esc, Cancel or a click outside declines.
//   kind  confirm    check the code matches the one on the device
//         authorize  a device asks to pair
//         service    a device asks to connect
//         pin        type the PIN (0000 filled in: what headsets use)
//         passkey    type the number shown on the device
//         show       type this code on the device (nothing to answer)
// From ~/Projects/dotfiles (bluetooth/PairingPrompt.qml).
Scope {
    id: root

    property bool open: false
    property int requestId: 0
    property string kind: ""
    property string device: ""
    property string value: ""

    readonly property bool needsInput: kind === "pin" || kind === "passkey"
    readonly property string title: kind === "service" ? "Allow " + device + "?"
                                  : kind === "show" ? "Pairing with " + device
                                  : kind === "pin" ? "PIN for " + device
                                  : kind === "passkey" ? "Passkey for " + device
                                  : "Pair with " + device + "?"
    readonly property string body: kind === "confirm" ? "Pair only if " + device + " shows this code too."
                                 : kind === "authorize" ? device + " wants to pair with this computer."
                                 : kind === "service" ? device + " wants to connect to this computer."
                                 : kind === "pin" ? "Headsets and speakers usually use 0000."
                                 : kind === "passkey" ? "Type the number shown on " + device + "."
                                 : "Type this code on " + device + "."
    readonly property string acceptText: kind === "service" ? "Allow" : kind === "show" ? "OK" : "Pair"

    IpcHandler {
        target: "btprompt"
        function ask(id: int, kind: string, device: string, value: string): void {
            root.requestId = id;
            root.kind = kind;
            root.device = device;
            root.value = value;
            root.open = true;
        }
        // BlueZ gave up (timeout, or the device went away)
        function cancel(): void { root.open = false }
    }

    function answer(accept, typed) {
        if (!open) return;
        open = false;
        if (kind === "show" || requestId === 0) return;      // nothing is waiting
        reply.command = ["gdbus", "call", "--session", "--dest", "dev.horizon.BluetoothAgent",
                         "--object-path", "/dev/horizon/BluetoothAgent", "--method", "dev.horizon.BluetoothAgent.Answer",
                         String(requestId), accept ? "true" : "false", needsInput ? (typed || "") : ""];
        reply.running = true;
    }
    Process { id: reply }

    LazyLoader {
        active: root.open

        PanelWindow {
            id: win

            screen: {
                const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
                for (const s of Quickshell.screens) if (s.name === name) return s;
                return Quickshell.screens[0];
            }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "horizon-polkit"     // same blur as the polkit card
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: 440
            implicitHeight: col.implicitHeight + 48
            color: "transparent"

            HyprlandFocusGrab {
                id: grab
                windows: [win]
                onCleared: root.answer(false, input.text)
            }
            Timer { running: true; interval: 60; onTriggered: grab.active = true }
            Component.onCompleted: Qt.callLater(() => (root.needsInput ? input : panel).forceActiveFocus())

            Rectangle {
                id: panel
                anchors.fill: parent
                radius: 10
                color: Theme.alpha(Theme.surface, Theme.popupAlpha)
                border.color: Theme.border
                border.width: 1
                focus: true
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) root.answer(false, input.text);
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.answer(true, input.text);
                    else return;
                    event.accepted = true;
                }

                Column {
                    id: col
                    x: 24
                    y: 24
                    width: parent.width - 48
                    spacing: 12

                    Text { width: parent.width; text: root.title; elide: Text.ElideRight; font.family: Theme.font; font.pixelSize: 16; color: Theme.fg }
                    Text { width: parent.width; text: root.body; wrapMode: Text.Wrap; font.family: Theme.font; font.pixelSize: 12; color: Theme.muted }
                    Text {
                        visible: root.kind === "confirm" || root.kind === "show"
                        text: root.value
                        font.family: Theme.font
                        font.pixelSize: 24
                        font.letterSpacing: 4
                        color: Theme.fg
                    }
                    Rectangle {
                        visible: root.needsInput
                        width: parent.width
                        height: 34
                        radius: 6
                        color: Theme.ground
                        border.width: 1
                        border.color: input.activeFocus ? Theme.accent : Theme.border
                        TextInput {
                            id: input
                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                            verticalAlignment: TextInput.AlignVCenter
                            text: root.kind === "pin" ? root.value : ""
                            clip: true
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 14
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) root.answer(false, text);
                                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.answer(true, text);
                                else return;
                                event.accepted = true;
                            }
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        spacing: 8
                        SettingsChip { visible: root.kind !== "show"; text: "Cancel"; onClicked: root.answer(false, input.text) }
                        SettingsChip { text: root.acceptText; current: true; onClicked: root.answer(true, input.text) }
                    }
                }
            }
        }
    }
}
