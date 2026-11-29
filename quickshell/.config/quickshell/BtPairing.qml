pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Bluetooth pairings started from Settings, and what happens when each ends:
// on success the device is trusted (so it reconnects by itself) and
// connected; on failure the list says "failed, try again".
// Also starts the pairing agent (horizon-bt-agent.service) only while the
// Bluetooth page is open or a pairing is in progress, and stops it 5 s after,
// so it doesn't sit in memory. From ~/Projects/dotfiles (Pairing.qml).
Singleton {
    id: root

    property var pending: []        // addresses being paired
    property var failed: []         // addresses whose last pairing didn't work
    property bool pageOpen: false
    readonly property bool needAgent: pageOpen || pending.length > 0

    onNeedAgentChanged: {
        if (needAgent) {
            stopAgent.stop();
            Quickshell.execDetached(["systemctl", "--user", "start", "horizon-bt-agent.service"]);
        } else stopAgent.restart();
    }
    Timer {
        id: stopAgent
        interval: 5000
        onTriggered: if (!root.needAgent) Quickshell.execDetached(["systemctl", "--user", "stop", "horizon-bt-agent.service"])
    }

    function start(device) {
        failed = failed.filter(a => a !== device.address);
        if (!pending.includes(device.address)) pending = pending.concat([device.address]);
        device.pair();
    }
    function hasFailed(device) { return failed.includes(device.address) }

    function settle(device) {
        if (!pending.includes(device.address) || device.pairing) return;
        pending = pending.filter(a => a !== device.address);
        if (device.paired) {
            device.trusted = true;
            if (!device.connected) device.connect();
        } else failed = failed.concat([device.address]);
    }

    Instantiator {
        model: Bluetooth.devices
        delegate: Connections {
            required property var modelData
            target: modelData
            function onPairedChanged() { root.settle(modelData) }
            function onPairingChanged() { root.settle(modelData) }
        }
    }
}
