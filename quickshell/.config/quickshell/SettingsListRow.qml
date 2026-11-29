import QtQuick

// A row in a list of things to pick or connect to (a network, a device, a
// sound output). `marked` is the one in use; `selected` is the keyboard's.
// An optional action ("Forget", "Remove") shows on hover or selection and
// asks once more ("Sure?") before it acts.
Rectangle {
    id: row

    property string title
    property string detail
    property color detailColor: Theme.dim
    property bool marked: false
    property bool selected: false
    property string actionText: ""
    property bool confirming: false

    signal clicked()
    signal action()

    function pressAction() {
        if (actionText === "") return;
        if (!confirming) { confirming = true; confirmTimeout.restart(); return; }
        confirming = false;
        action();
    }
    Timer { id: confirmTimeout; interval: 3000; onTriggered: row.confirming = false }
    onSelectedChanged: if (!selected) confirming = false

    width: parent ? parent.width : 0
    height: 38
    radius: 6
    color: selected ? Theme.raised : area.containsMouse ? Theme.hover : "transparent"

    // the horizon line under the keyboard's row
    Rectangle {
        visible: row.selected
        x: 28
        width: Math.min(parent.width * 0.4, 140)
        anchors.bottom: parent.bottom
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.alpha(Theme.accent, 0) }
            GradientStop { position: 0.5; color: Theme.accent }
            GradientStop { position: 1.0; color: Theme.alpha(Theme.accent, 0) }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.clicked()
    }
    // the one in use
    Rectangle {
        visible: row.marked
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 6; height: 6; radius: 3
        color: Theme.accent
    }
    Text {
        anchors { left: parent.left; leftMargin: 28; right: actionButton.visible ? actionButton.left : detailText.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        text: row.title
        elide: Text.ElideRight
        font.family: Theme.font
        font.pixelSize: 13
        color: row.marked ? Theme.fg : Theme.muted
    }
    Rectangle {
        id: actionButton
        visible: row.actionText !== "" && (area.containsMouse || actionArea.containsMouse || row.selected || row.confirming)
        anchors { right: detailText.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        width: actionLabel.implicitWidth + 18
        height: 24
        radius: 5
        color: actionArea.containsMouse ? Theme.hover : "transparent"
        border.width: 1
        border.color: row.confirming ? Theme.amber : Theme.border
        Text {
            id: actionLabel
            anchors.centerIn: parent
            text: row.confirming ? "Sure?" : row.actionText
            font.family: Theme.font
            font.pixelSize: 11
            color: row.confirming ? Theme.amber : Theme.muted
        }
        MouseArea { id: actionArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: row.pressAction() }
    }
    Text {
        id: detailText
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        text: row.detail
        font.family: Theme.font
        font.pixelSize: 12
        color: row.detailColor
    }
}
