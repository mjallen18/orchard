import QtQuick
import ".."

// A text field with a placeholder; `secret` hides the text. Never log or
// persist a secret field's text: callers clear it once used.
Rectangle {
    id: root

    property alias text: input.text
    property string placeholder: ""
    property bool secret: false
    signal accepted

    function focusField() {
        input.forceActiveFocus();
    }

    width: parent ? parent.width : 0
    height: Tokens.ccFieldHeight
    radius: 6
    color: Tokens.ccFieldFill
    border.width: input.activeFocus ? 2 : 0
    border.color: Tokens.accent

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        verticalAlignment: TextInput.AlignVCenter
        echoMode: root.secret ? TextInput.Password : TextInput.Normal
        color: Tokens.textPrimary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
        clip: true
        onAccepted: root.accepted()
    }

    Text {
        visible: input.text.length === 0
        anchors.fill: parent
        anchors.leftMargin: 8
        verticalAlignment: Text.AlignVCenter
        text: root.placeholder
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }
}
