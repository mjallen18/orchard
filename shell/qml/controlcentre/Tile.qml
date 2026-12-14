import QtQuick
import "../bar"
import ".."

// A two-cell capsule Control Centre module (Wi-Fi, Bluetooth, Focus): the disc
// toggles, the label opens the picker. State comes from lib/ccmodel.js.
GlassModule {
    id: root

    property string title: ""
    property string subtitle: ""
    property string iconName: ""
    property bool on: false
    // False greys the tile out and disables the toggle (hardware kill, no adapter).
    property bool tileEnabled: true
    property bool expanded: false
    // Focus has no picker: the whole capsule toggles.
    property bool expandable: true
    signal toggled
    signal expandRequested

    width: Tokens.ccCell * 2 + Tokens.ccGap
    height: Tokens.ccCell
    opacity: tileEnabled ? 1 : 0.5
    color: root.expanded ? Tokens.ccIconOffFill : Tokens.ccCardFill

    Rectangle {
        id: disc
        x: (parent.height - height) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: Tokens.ccDiscSize
        height: width
        radius: width / 2
        color: root.on ? Tokens.ccDiscOn : Tokens.ccIconOffFill

        Glyph {
            anchors.centerIn: parent
            name: root.iconName
            color: root.on ? Tokens.ccGlyphOn : Tokens.textPrimary
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.tileEnabled
            onClicked: root.toggled()
        }
    }

    Column {
        anchors.left: disc.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter

        Text {
            width: parent.width
            text: root.title
            elide: Text.ElideRight
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.panelFontSize
            font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            visible: text !== ""
            text: root.subtitle
            elide: Text.ElideRight
            color: Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.ccTileSubtitleSize
        }
    }

    MouseArea {
        anchors.left: disc.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        enabled: root.tileEnabled
        onClicked: root.expandable ? root.expandRequested() : root.toggled()
    }
}
