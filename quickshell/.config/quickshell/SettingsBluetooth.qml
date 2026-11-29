import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

// Bluetooth: on / off, your devices and the ones found nearby. While this
// page shows, the adapter looks for devices, accepts pairing, and the pairing
// agent runs (BtPairing.qml); all three stop when you leave it.
Item {
    id: root

    readonly property string hint: "↑↓ ↵ connect / pair  ·  del remove"
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool blocked: !!adapter && adapter.state === BluetoothAdapterState.Blocked
    readonly property bool on: !!adapter && adapter.enabled && !blocked

    // connected, then paired, then found; nameless gadgets (a bare address) are left out
    readonly property var addressLike: /^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i
    readonly property var devices: !on ? [] : Bluetooth.devices.values
        .filter(d => d.paired || d.connected || (d.name !== "" && !addressLike.test(d.name)))
        .sort((a, b) => (b.connected - a.connected) || ((b.paired ? 1 : 0) - (a.paired ? 1 : 0)) || a.name.localeCompare(b.name))
    readonly property var connectedDevices: devices.filter(d => d.connected)

    property int selected: 0
    property bool wasPairable: false

    function look(start) {
        if (!adapter || !on) return;
        if (start) { wasPairable = adapter.pairable; adapter.pairable = true; adapter.discovering = true; }
        else { adapter.discovering = false; adapter.pairable = wasPairable; }
    }
    Component.onCompleted: { BtPairing.pageOpen = true; look(true) }
    Component.onDestruction: { look(false); BtPairing.pageOpen = false }
    onOnChanged: if (on) look(true)

    function activate(d) {
        if (!d) return;
        if (d.pairing) d.cancelPair();
        else if (d.connected) d.disconnect();
        else if (d.paired) d.connect();
        else BtPairing.start(d);
    }

    Process { id: unblock; command: ["rfkill", "unblock", "bluetooth"] }
    function toggle() {
        if (blocked) unblock.running = true;
        else if (adapter) adapter.enabled = !adapter.enabled;
    }

    function handleKey(event) {
        const k = event.key;
        if (k === Qt.Key_Down) selected = Math.min(devices.length - 1, selected + 1);
        else if (k === Qt.Key_Up) selected = Math.max(0, selected - 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) activate(devices[selected]);
        else if (k === Qt.Key_Delete) { const r = rows.itemAt(selected); if (r) r.pressAction(); }
        else return false;
        return true;
    }

    Text {
        id: heading
        text: "Bluetooth"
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
                title: "Bluetooth"
                description: !root.adapter ? "No Bluetooth adapter (if it's blocked: rfkill unblock bluetooth)"
                           : root.blocked ? "Off: the radio is blocked"
                           : !root.on ? "Off"
                           : root.connectedDevices.length === 0 ? "On"
                           : root.connectedDevices.length === 1 ? "Connected to " + root.connectedDevices[0].name
                           : "Connected to " + root.connectedDevices.length + " devices"
                SettingsSwitch { visible: !!root.adapter; checked: root.on; onToggled: root.toggle() }
            }

            SettingsHeading { visible: root.on; text: "Devices" }
            Text {
                visible: root.on
                width: parent.width
                bottomPadding: 8
                text: "To add a device, put it in pairing mode (usually: hold its power button until the light flashes), then pick it."
                wrapMode: Text.Wrap
                font.family: Theme.font
                font.pixelSize: 11
                color: Theme.dim
            }

            Repeater {
                id: rows
                model: root.devices

                delegate: SettingsListRow {
                    required property var modelData
                    required property int index
                    readonly property bool failed: BtPairing.hasFailed(modelData)
                    title: modelData.name || modelData.address
                    marked: modelData.connected
                    selected: root.selected === index
                    detail: modelData.pairing ? "pairing…"
                          : failed ? "failed, try again"
                          : modelData.state === BluetoothDeviceState.Connecting ? "connecting…"
                          : modelData.connected ? (modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : "connected")
                          : modelData.paired ? "paired" : "pair"
                    detailColor: modelData.connected ? Theme.accent : failed ? Theme.amber : Theme.dim
                    actionText: modelData.paired ? "Remove" : ""
                    onAction: modelData.forget()
                    onClicked: { root.selected = index; root.activate(modelData) }
                }
            }

            Text {
                visible: root.on && root.devices.length === 0
                topPadding: 14
                text: "Searching…"
                font.family: Theme.font
                font.pixelSize: 13
                color: Theme.dim
            }
        }
    }
}
