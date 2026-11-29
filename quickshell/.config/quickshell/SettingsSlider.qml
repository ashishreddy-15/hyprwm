import QtQuick

// A level from 0 to 1 with its percentage: drag or click the track, or scroll.
// The fill has the sky-to-accent gradient of the bar's meters.
Item {
    id: slider

    property real value: 0
    property bool muted: false
    signal moved(real value)

    width: 240
    height: 24

    function setFrom(x) { slider.moved(Math.max(0, Math.min(1, x / track.width))) }

    Rectangle {
        id: track
        anchors { left: parent.left; right: label.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        height: 4
        radius: 2
        color: Theme.border
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, slider.value))
            height: parent.height
            radius: parent.radius
            opacity: slider.muted ? 0.35 : 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.sky }
                GradientStop { position: 1.0; color: Theme.accent }
            }
        }
        Rectangle {
            x: parent.width * Math.max(0, Math.min(1, slider.value)) - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 12; height: 12; radius: 6
            color: slider.muted ? Theme.muted : Theme.fg
        }
    }
    MouseArea {
        anchors { fill: track; topMargin: -10; bottomMargin: -10 }
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => slider.setFrom(mouse.x)
        onPositionChanged: mouse => { if (pressed) slider.setFrom(mouse.x) }
        onWheel: wheel => slider.moved(Math.max(0, Math.min(1, slider.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
    Text {
        id: label
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 44
        horizontalAlignment: Text.AlignRight
        text: slider.muted ? "muted" : Math.round(slider.value * 100) + "%"
        font.family: Theme.font
        font.pixelSize: 12
        color: slider.muted ? Theme.dim : Theme.muted
    }
}
