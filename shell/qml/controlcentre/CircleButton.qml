import QtQuick
import "../bar"
import ".."

// A one-cell round Control Centre button. `on` fills it white with an accent
// glyph, as macOS 26 shows an active toggle.
GlassModule {
    id: root

    property string iconName: ""
    property bool on: false
    signal clicked

    width: Tokens.ccCell
    height: Tokens.ccCell
    color: root.on ? Tokens.ccDiscOn : area.pressed ? Tokens.ccIconOffFill : Tokens.ccCardFill

    Glyph {
        anchors.centerIn: parent
        implicitSize: 22
        name: root.iconName
        color: root.on ? Tokens.ccGlyphOn : Tokens.textPrimary
    }

    MouseArea {
        id: area
        anchors.fill: parent
        onClicked: root.clicked()
    }
}
