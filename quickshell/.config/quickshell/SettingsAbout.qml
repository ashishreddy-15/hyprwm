import QtQuick
import Quickshell
import Quickshell.Io

// About: the system, how full it is, and what it's made of. The values come
// from scripts/sysinfo.py, read again every few seconds while this shows.
// "Copy details" leaves out the user and host name, so it is safe to paste
// into a bug report.
Item {
    id: root

    property var info: null
    property bool copied: false
    readonly property string hint: "↑↓ scroll  ·  c copy details"

    function gib(bytes) { return (bytes / 1073741824).toFixed(1) }
    function usage(part) { return part ? gib(part.used) + " of " + gib(part.total) + " GiB" : "-" }
    function fraction(part) { return part && part.total > 0 ? part.used / part.total : 0 }
    function uptimeText() {
        if (!info || info.uptime === undefined) return "-";
        const min = Math.floor(info.uptime / 60), d = Math.floor(min / 1440), h = Math.floor(min % 1440 / 60), m = min % 60;
        return d > 0 ? d + " d " + h + " h" : h > 0 ? h + " h " + m + " min" : m + " min";
    }
    function installedText() {
        if (!info || !info.installed) return "";
        const days = Math.floor((info.now - info.installed) / 86400);
        return "Installed " + Qt.formatDate(new Date(info.installed * 1000), "d MMM yyyy") + "  ·  "
             + (days <= 0 ? "today" : days === 1 ? "1 day ago" : days + " days ago");
    }

    // [heading, [[name, value]]]; rows without a value are left out
    readonly property var groups: {
        const i = info || ({});
        const battery = i.battery
            ? i.battery.health + "% of its original capacity" + (i.battery.cycles ? "  ·  " + i.battery.cycles + " cycles" : "")
            : "";
        const raw = [
            ["Software", [
                ["Horizon", i.setup],
                ["Hyprland", i.hyprland],
                ["Quickshell", i.quickshell],
                ["Kernel", i.kernel],
                ["Packages", i.packages ? i.packages + " rpm" : ""],
                ["Uptime", info ? uptimeText() : ""],
            ]],
            ["Hardware", [
                ["Model", i.model],
                ["Processor", i.cpu],
                ["Graphics", (i.gpus || []).join(", ")],
                ["Battery health", battery],
            ]],
            ["Displays", (i.displays || []).map(d => [d.name, d.mode + (d.model && !d.model.startsWith("0x") ? "  ·  " + d.model : "")])],
        ];
        return raw.map(g => ({ title: g[0], rows: g[1].filter(r => r[1]) })).filter(g => g.rows.length > 0);
    }

    function details() {
        const lines = [info.os || ""];
        for (const g of groups) {
            lines.push("", g.title);
            for (const r of g.rows) lines.push("  " + r[0] + ": " + r[1]);
        }
        lines.push("", "Memory: " + usage(info.memory), "Disk (/): " + usage(info.disk));
        return lines.join("\n");
    }
    function copy() {
        if (!info) return;
        Quickshell.execDetached(["wl-copy", "--", details()]);
        copied = true;
        copiedTimer.restart();
    }
    Timer { id: copiedTimer; interval: 2000; onTriggered: root.copied = false }

    function handleKey(event) {
        const max = Math.max(0, flick.contentHeight - flick.height);
        const scroll = d => flick.contentY = Math.max(0, Math.min(max, flick.contentY + d));
        if (event.key === Qt.Key_Down) scroll(60);
        else if (event.key === Qt.Key_Up) scroll(-60);
        else if (event.key === Qt.Key_PageDown) scroll(flick.height * 0.9);
        else if (event.key === Qt.Key_PageUp) scroll(-flick.height * 0.9);
        else if (event.key === Qt.Key_C) copy();
        else return false;
        return true;
    }

    Process {
        id: probe
        running: true
        command: [Theme.scripts + "sysinfo.py"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.info = JSON.parse(text) } catch (e) {} }
        }
    }
    Timer { interval: 5000; running: true; repeat: true; onTriggered: probe.running = true }

    component Label: Text {
        font.family: Theme.font
        font.pixelSize: 13
        color: Theme.muted
    }

    component Meter: Rectangle {
        id: meter
        property string title
        property string detail
        property real value: 0

        height: 76
        radius: 8
        color: Theme.ground
        border.width: 1
        border.color: Theme.border

        Label { x: 14; y: 12; text: meter.title; color: Theme.fg }
        Label {
            anchors { right: parent.right; rightMargin: 14 }
            y: 12
            text: Math.round(meter.value * 100) + "%"
            color: meter.value >= 0.9 ? Theme.red : meter.value >= 0.75 ? Theme.amber : Theme.muted
        }
        Label { x: 14; y: 33; text: meter.detail; color: Theme.dim; font.pixelSize: 11 }
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
            height: 3
            radius: 1.5
            color: Theme.border
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, meter.value))
                height: parent.height
                radius: parent.radius
                // the sky-to-accent gradient of the bar's meters
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.sky }
                    GradientStop { position: 1.0; color: Theme.accent }
                }
            }
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        contentHeight: column.height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: flick.width
            spacing: 0

            // ── the horizon photo, with the system's name on the dark ground ──
            Rectangle {
                width: parent.width
                height: 150
                radius: 8
                color: Theme.ground
                clip: true

                Image {
                    anchors.fill: parent
                    source: Theme.wallpaper
                    fillMode: Image.PreserveAspectCrop
                    verticalAlignment: Image.AlignVCenter
                    sourceSize.width: 1280
                    asynchronous: true
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.45; color: Theme.alpha(Theme.bg, 0) }
                        GradientStop { position: 1.0; color: Theme.alpha(Theme.bg, 0.92) }
                    }
                }
                Column {
                    anchors { left: parent.left; bottom: parent.bottom; margins: 14 }
                    spacing: 2
                    Label { text: "Horizon"; color: Theme.fg; font.pixelSize: 22 }
                    Label { text: "Hyprland and Quickshell on " + ((root.info && root.info.os) || "Fedora"); color: Theme.fg; font.pixelSize: 11 }
                }
            }

            // ── who and since when ──
            Item {
                width: parent.width
                height: 56
                Column {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    spacing: 3
                    Label { text: (root.info && root.info.user) || " "; color: Theme.fg }
                    Label { text: root.installedText() || " "; color: Theme.dim; font.pixelSize: 11 }
                }
                SettingsChip {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: root.copied ? "Copied" : "Copy details"
                    current: root.copied
                    onClicked: root.copy()
                }
            }

            Row {
                width: parent.width
                spacing: 10
                readonly property int count: swapMeter.visible ? 3 : 2
                readonly property real cell: (width - spacing * (count - 1)) / count
                Meter { width: parent.cell; title: "Memory"; detail: root.usage(root.info && root.info.memory); value: root.fraction(root.info && root.info.memory) }
                Meter { width: parent.cell; title: "Disk"; detail: root.usage(root.info && root.info.disk); value: root.fraction(root.info && root.info.disk) }
                Meter {
                    id: swapMeter
                    width: parent.cell
                    visible: !!(root.info && root.info.swap && root.info.swap.total > 0)
                    title: "Swap"
                    detail: root.usage(root.info && root.info.swap)
                    value: root.fraction(root.info && root.info.swap)
                }
            }

            Repeater {
                model: root.groups

                delegate: Column {
                    id: group
                    required property var modelData
                    width: column.width

                    Label {
                        topPadding: 18
                        bottomPadding: 6
                        text: group.modelData.title.toUpperCase()
                        color: Theme.accent
                        font.pixelSize: 10
                        font.letterSpacing: 1.5
                    }
                    Repeater {
                        model: group.modelData.rows
                        delegate: Item {
                            id: fact
                            required property var modelData
                            width: group.width
                            height: Math.max(30, value.implicitHeight + 12)

                            Label { anchors.verticalCenter: parent.verticalCenter; text: fact.modelData[0] }
                            Label {
                                id: value
                                x: 160
                                width: parent.width - x
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignRight
                                wrapMode: Text.Wrap
                                text: fact.modelData[1]
                                color: Theme.fg
                            }
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
                        }
                    }
                }
            }
        }
    }
}
