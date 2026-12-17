import QtQuick
import ".."

// A full-width capsule button of the authentication sheets (macOS 27 alert
// style): `primary` is the accent-filled action.
Rectangle {
    id: btn

    property string text: ""
    property bool primary: false
    property bool active: true
    signal clicked

    width: parent ? parent.width : 0
    height: Tokens.sheetButtonHeight
    radius: height / 2
    color: btn.primary ? Tokens.accent : Tokens.sheetButtonFill
    opacity: btn.active ? 1 : 0.4

    Text {
        anchors.centerIn: parent
        text: btn.text
        color: btn.primary ? Tokens.textOnAccent : Tokens.textPrimary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.panelFontSize
        font.weight: Font.Medium
    }
    MouseArea {
        anchors.fill: parent
        enabled: btn.active
        onClicked: btn.clicked()
    }
}
