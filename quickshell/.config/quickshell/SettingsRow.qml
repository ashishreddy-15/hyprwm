import QtQuick

// A row in a Settings page: a title and a short description on the left,
// a control (a switch, a slider) on the right.
//   SettingsRow { title: "Mute"; description: "…"; SettingsSwitch { … } }
Item {
    id: row

    property string title
    property string description
    default property alias control: slot.data

    width: parent ? parent.width : 0
    height: Math.max(52, texts.implicitHeight + 20)

    Column {
        id: texts
        anchors { left: parent.left; right: slot.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
        spacing: 3
        Text { width: parent.width; text: row.title; elide: Text.ElideRight; font.family: Theme.font; font.pixelSize: 13; color: Theme.fg }
        Text {
            visible: row.description !== ""
            width: parent.width
            text: row.description
            wrapMode: Text.Wrap
            font.family: Theme.font
            font.pixelSize: 11
            color: Theme.dim
        }
    }
    Item {
        id: slot
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: childrenRect.width
        height: childrenRect.height
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
}
