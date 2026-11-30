import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Battery warnings: once at 15% and once more at 5% while discharging; plugging
// in resets them. Reacts to UPower changes only (no polling). Sent through
// notify-send, so they arrive like any other notification (stack tag
// "battery": the critical one replaces the low one).
Scope {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool discharging: battery !== null && battery.ready && battery.isLaptopBattery
        && battery.state === UPowerDeviceState.Discharging
    // percentage is 0–1 in this Quickshell (0–100 in older ones), as in Bar.qml
    readonly property int pct: !battery ? 100
        : Math.round(battery.percentage > 1 ? battery.percentage : battery.percentage * 100)
    property int sent: 0   // 0 nothing, 1 low sent, 2 critical sent

    function notify(urgency, title, body) {
        Quickshell.execDetached(["notify-send", "-a", "battery", "-u", urgency,
            "-h", "string:x-dunst-stack-tag:battery", title, body]);
    }
    function check() {
        if (!discharging) sent = 0;
        else if (pct <= 5 && sent < 2) { notify("critical", "Battery critical", pct + "% left, plug in now"); sent = 2; }
        else if (pct <= 15 && sent < 1) { notify("normal", "Battery low", pct + "% left"); sent = 1; }
    }

    onDischargingChanged: check()
    onPctChanged: check()
    Component.onCompleted: check()
}
