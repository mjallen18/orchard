import QtQuick
import ".."

// A small grey section label ("Known Networks"); with `collapsible` it is a
// disclosure row whose chevron shows `expanded`.
Item {
    id: root

    property string text: ""
    property bool collapsible: false
    property bool expanded: true
    signal clicked

    width: parent ? parent.width : 0
    height: 24

    Rectangle {
        anchors.fill: parent
        radius: Tokens.menuItemRadius
        visible: root.collapsible && mouse.containsMouse
        color: Qt.rgba(1, 1, 1, 0.08)
    }
    Text {
        x: Tokens.menuItemPaddingX
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.panelFontSize - 1
        font.weight: Font.DemiBold
    }
    Text {
        visible: root.collapsible
        anchors.right: parent.right
        anchors.rightMargin: Tokens.menuItemPaddingX + 2
        anchors.verticalCenter: parent.verticalCenter
        text: "›"
        rotation: root.expanded ? 90 : 0
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.panelFontSize + 3
        Behavior on rotation { NumberAnimation { duration: Tokens.animFast } }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.collapsible
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
