import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Sound: volume and mute for the output and the microphone, and which device
// each one uses.
Item {
    id: root

    readonly property string hint: "click or scroll the sliders"
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property var sources: Pipewire.nodes.values.filter(n => !n.isSink && !n.isStream && n.audio)

    function name(node) { return node ? (node.nickname || node.description || node.name) : "none" }
    function vol(node) { return node && node.audio && isFinite(node.audio.volume) ? node.audio.volume : 0 }

    // PipeWire reports names and levels only for nodes something tracks
    PwObjectTracker { objects: root.sinks.concat(root.sources).concat([root.sink, root.source]).filter(n => n) }

    Text {
        id: heading
        text: "Sound"
        font.family: Theme.font
        font.pixelSize: 18
        color: Theme.fg
    }

    Flickable {
        anchors { top: heading.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        contentHeight: column.height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: parent.width

            SettingsRow {
                title: "Output"
                description: root.name(root.sink)
                Row {
                    spacing: 16
                    SettingsSlider {
                        anchors.verticalCenter: parent.verticalCenter
                        value: root.vol(root.sink)
                        muted: !!root.sink && !!root.sink.audio && root.sink.audio.muted
                        onMoved: v => { if (root.sink && root.sink.audio) root.sink.audio.volume = v }
                    }
                    SettingsSwitch {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: !!root.sink && !!root.sink.audio && !root.sink.audio.muted
                        onToggled: if (root.sink && root.sink.audio) root.sink.audio.muted = !root.sink.audio.muted
                    }
                }
            }
            SettingsRow {
                title: "Microphone"
                description: root.name(root.source)
                Row {
                    spacing: 16
                    SettingsSlider {
                        anchors.verticalCenter: parent.verticalCenter
                        value: root.vol(root.source)
                        muted: !!root.source && !!root.source.audio && root.source.audio.muted
                        onMoved: v => { if (root.source && root.source.audio) root.source.audio.volume = v }
                    }
                    SettingsSwitch {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: !!root.source && !!root.source.audio && !root.source.audio.muted
                        onToggled: if (root.source && root.source.audio) root.source.audio.muted = !root.source.audio.muted
                    }
                }
            }

            SettingsHeading { text: "Output device" }
            Repeater {
                model: root.sinks
                delegate: SettingsListRow {
                    required property var modelData
                    title: root.name(modelData)
                    marked: modelData === root.sink
                    detail: modelData === root.sink ? "in use" : ""
                    detailColor: Theme.accent
                    onClicked: Pipewire.preferredDefaultAudioSink = modelData
                }
            }

            SettingsHeading { visible: root.sources.length > 0; text: "Input device" }
            Repeater {
                model: root.sources
                delegate: SettingsListRow {
                    required property var modelData
                    title: root.name(modelData)
                    marked: modelData === root.source
                    detail: modelData === root.source ? "in use" : ""
                    detailColor: Theme.accent
                    onClicked: Pipewire.preferredDefaultAudioSource = modelData
                }
            }
        }
    }
}
