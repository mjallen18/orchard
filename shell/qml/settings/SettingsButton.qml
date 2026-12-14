import QtQuick
import ".."

// A small push button ("Connect", "Details…"). `prominent` is the accent
// default button; `destructive` draws red text.
Rectangle {
    id: root

    property string text: ""
    property bool prominent: false
    property bool destructive: false
    signal clicked

    implicitWidth: label.implicitWidth + Tokens.setButtonPadX * 2
    implicitHeight: Tokens.setButtonHeight
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: root.prominent ? Tokens.accent : Tokens.setButtonFill
    opacity: area.pressed ? 0.7 : (root.enabled ? 1 : 0.4)

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.destructive ? Tokens.errorColor : root.prominent ? Tokens.textOnAccent : Tokens.textPrimary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
        font.weight: Font.Medium
    }

    MouseArea {
        id: area
        anchors.fill: parent
        onClicked: root.clicked()
    }
}
