import QtQuick

// On / off switch.
Rectangle {
    id: sw

    property bool checked: false
    property color tone: Theme.accent
    signal toggled()

    width: 34
    height: 18
    radius: 9
    color: checked ? Theme.alpha(tone, 0.25) : Theme.raised
    border.width: 1
    border.color: checked ? tone : Theme.border

    Spring { id: knob; preset: Theme.springs.settle; to: sw.checked ? 18 : 2 }
    Rectangle {
        x: knob.value
        anchors.verticalCenter: parent.verticalCenter
        width: 14; height: 14; radius: 7
        color: sw.checked ? sw.tone : Theme.muted
    }
    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: sw.toggled() }
}
