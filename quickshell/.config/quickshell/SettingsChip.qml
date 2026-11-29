import QtQuick

// A small button used in the Settings window: tabs, light/dark, steppers.
Rectangle {
    id: chip

    property string text
    property bool current: false
    signal clicked()

    implicitWidth: label.implicitWidth + 26
    implicitHeight: 30
    radius: 6
    color: current ? Theme.raised : area.containsMouse ? Theme.hover : "transparent"
    border.width: 1
    border.color: current ? Theme.accent : Theme.border

    Text {
        id: label
        anchors.centerIn: parent
        text: chip.text
        font.family: Theme.font
        font.pixelSize: 13
        color: chip.current ? Theme.fg : Theme.muted
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.clicked()
    }
}
