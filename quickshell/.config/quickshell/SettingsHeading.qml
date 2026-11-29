import QtQuick

// A small group heading inside a Settings page.
Text {
    property bool first: false
    topPadding: first ? 4 : 20
    bottomPadding: 6
    font.family: Theme.font
    font.pixelSize: 10
    font.letterSpacing: 1.5
    font.capitalization: Font.AllUppercase
    color: Theme.accent
}
