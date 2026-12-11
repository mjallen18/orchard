import QtQuick
import ".."

// Title row of a Control Centre list ("Wi-Fi", "Bluetooth") with its switch
// (none for lists that have no on/off, like Sound).
Item {
    id: root

    property string title: ""
    property bool checked: false
    property bool switchEnabled: true
    property bool hasSwitch: true
    signal toggled

    width: parent ? parent.width : 0
    height: Tokens.ccRowHeight + 4

    Text {
        x: Tokens.menuItemPaddingX
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        color: Tokens.textPrimary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.panelFontSize + 2
        font.weight: Font.DemiBold
    }
    MacSwitch {
        visible: root.hasSwitch
        anchors.right: parent.right
        anchors.rightMargin: Tokens.menuItemPaddingX
        anchors.verticalCenter: parent.verticalCenter
        checked: root.checked
        enabled: root.switchEnabled
        opacity: enabled ? 1 : 0.5
        onToggled: root.toggled()
    }
}
