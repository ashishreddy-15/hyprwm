import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

// Wi-Fi: on / off, and the networks around you. Networks are scanned for only
// while this page shows. A new secured network asks for its password under
// it; that one is joined through nmcli, reading the password from a pipe so
// it never appears on a command line.
Item {
    id: root

    readonly property string hint: "↑↓ ↵ connect  ·  del forget"
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null

    // connected first, then saved ones, then by name (not by signal: that
    // changes every scan, and a list that re-sorts would lose your place)
    readonly property var networks: !wifi || !Networking.wifiEnabled ? [] : wifi.networks.values.slice().sort((a, b) =>
        (b.connected - a.connected) || ((b.known ? 1 : 0) - (a.known ? 1 : 0)) || a.name.localeCompare(b.name))
    readonly property var connected: networks.find(n => n.connected) ?? null

    property int selected: 0
    property string askingFor: ""       // network that shows the password field
    property string joining: ""         // network being joined with a password
    property string error: ""

    Component.onCompleted: if (wifi) wifi.scannerEnabled = true
    Component.onDestruction: if (wifi) wifi.scannerEnabled = false
    onWifiChanged: if (wifi) wifi.scannerEnabled = true

    function isOpen(n) { return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe }
    function activate(n) {
        if (!n) return;
        error = "";
        if (n.connected) n.disconnect();
        else if (n.known || isOpen(n)) n.connect();
        else askingFor = askingFor === n.name ? "" : n.name;
    }

    // ── joining a new secured network ──
    property string secret: ""
    function join(name, password) {
        if (joinProc.running || password === "") return;
        askingFor = "";
        joining = name;
        error = "";
        secret = password;
        joinProc.command = ["nmcli", "--ask", "--wait", "40", "device", "wifi", "connect", name];
        joinProc.running = true;
    }
    Process {
        id: joinProc
        stdinEnabled: true
        stderr: StdioCollector { id: joinErr }
        onStarted: {
            write(root.secret + "\n");
            root.secret = "";
            stdinEnabled = false;          // closes stdin
        }
        onExited: code => {
            if (code !== 0) {
                const msg = joinErr.text.trim().split("\n").pop() || "";
                root.error = "Couldn't join " + root.joining
                    + (/secrets|password|psk/i.test(msg) ? ": wrong password?" : msg ? ": " + msg.replace(/^Error:\s*/, "") : ".");
            }
            root.joining = "";
            stdinEnabled = true;
        }
    }

    function handleKey(event) {
        const k = event.key;
        if (k === Qt.Key_Down) selected = Math.min(networks.length - 1, selected + 1);
        else if (k === Qt.Key_Up) selected = Math.max(0, selected - 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) activate(networks[selected]);
        else if (k === Qt.Key_Delete) { const r = rows.itemAt(selected); if (r) r.row.pressAction(); }
        else return false;
        return true;
    }
    onSelectedChanged: Qt.callLater(() => {
        const r = rows.itemAt(selected);
        if (!r) return;
        const y = r.y + column.y;
        if (y < flick.contentY) flick.contentY = y;
        else if (y + r.height > flick.contentY + flick.height) flick.contentY = y + r.height - flick.height;
    })

    Text {
        id: heading
        text: "Wi-Fi"
        font.family: Theme.font
        font.pixelSize: 18
        color: Theme.fg
    }

    Flickable {
        id: flick
        anchors { top: heading.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        contentHeight: column.height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: flick.width

            SettingsRow {
                title: "Wi-Fi"
                description: !root.wifi ? "No Wi-Fi adapter"
                           : !Networking.wifiHardwareEnabled ? "Blocked by the hardware switch or airplane mode"
                           : !Networking.wifiEnabled ? "Off"
                           : root.joining !== "" ? "Joining " + root.joining + "…"
                           : root.connected ? "Connected to " + root.connected.name : "Not connected"
                SettingsSwitch {
                    visible: !!root.wifi
                    checked: Networking.wifiEnabled
                    onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                }
            }

            Text {
                visible: root.error !== ""
                width: parent.width
                topPadding: 10
                text: root.error
                wrapMode: Text.Wrap
                font.family: Theme.font
                font.pixelSize: 12
                color: Theme.red
            }

            SettingsHeading { visible: root.networks.length > 0; text: "Networks" }

            Repeater {
                id: rows
                model: root.networks

                delegate: Column {
                    id: entry
                    required property var modelData
                    required property int index
                    readonly property alias row: listRow
                    readonly property bool asking: root.askingFor === modelData.name
                    width: column.width

                    SettingsListRow {
                        id: listRow
                        title: entry.modelData.name || "(hidden network)"
                        marked: entry.modelData.connected
                        selected: root.selected === entry.index
                        detail: entry.modelData.state === NetworkState.Connecting || root.joining === entry.modelData.name ? "connecting…"
                              : (root.isOpen(entry.modelData) ? "open  " : entry.modelData.known ? "" : "locked  ")
                                + Math.round(entry.modelData.signalStrength * 100) + "%"
                        detailColor: entry.modelData.connected ? Theme.accent : Theme.dim
                        actionText: entry.modelData.known ? "Forget" : ""
                        onAction: entry.modelData.forget()
                        onClicked: { root.selected = entry.index; root.activate(entry.modelData) }
                    }

                    // password, under the network that needs one
                    Rectangle {
                        visible: entry.asking
                        x: 28
                        width: parent.width - 28
                        height: visible ? 40 : 0
                        color: "transparent"
                        Rectangle {
                            anchors { fill: parent; topMargin: 4; bottomMargin: 4 }
                            radius: 6
                            color: Theme.ground
                            border.width: 1
                            border.color: pass.activeFocus ? Theme.accent : Theme.border
                            TextInput {
                                id: pass
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                clip: true
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 13
                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { root.join(entry.modelData.name, text); text = ""; event.accepted = true }
                                    else if (event.key === Qt.Key_Escape) { root.askingFor = ""; text = ""; event.accepted = true }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: pass.text === ""
                                    text: "Password, then Enter (Esc cancels)"
                                    font: pass.font
                                    color: Theme.dim
                                }
                            }
                        }
                    }
                    onAskingChanged: if (asking) Qt.callLater(() => pass.forceActiveFocus())
                }
            }

            Text {
                visible: !!root.wifi && Networking.wifiEnabled && root.networks.length === 0
                topPadding: 14
                text: "Searching…"
                font.family: Theme.font
                font.pixelSize: 13
                color: Theme.dim
            }
        }
    }
}
