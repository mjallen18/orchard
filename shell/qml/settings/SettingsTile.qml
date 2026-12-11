import QtQuick
import "../bar"
import ".."

// A coloured rounded square with a white glyph: the sidebar and pane-header
// icons of System Settings.
Rectangle {
    id: root

    property string glyph: ""
    property color tint: Tokens.setTileBlue
    property int size: Tokens.setRowTile

    width: root.size
    height: root.size
    radius: Math.round(root.size * 0.26)
    color: root.tint

    Glyph {
        anchors.centerIn: parent
        name: root.glyph
        implicitSize: Math.round(root.size * 0.64)
        color: "white"
    }
}
