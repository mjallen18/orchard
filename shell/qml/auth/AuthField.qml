import QtQuick
import ".."

// The secret field of the authentication sheets (PIN, password). A focus
// scope, so `focus: true` on one field hands it the keyboard as soon as the
// surface is activated. Callers clear `text` once it is used; it is never
// logged. `echo` shows what is typed (a PAM prompt that asks for it).
FocusScope {
    id: fld

    property alias text: input.text
    property string placeholder: ""
    property bool echo: false
    property bool active: true
    signal accepted

    width: parent ? parent.width : 0
    height: Tokens.pinentryFieldHeight
    opacity: fld.active ? 1 : 0.5

    Rectangle {
        anchors.fill: parent
        radius: 6
        color: Tokens.ccFieldFill
        border.width: input.activeFocus && fld.active ? 2 : 0
        border.color: Tokens.accent
    }
    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        focus: true
        readOnly: !fld.active
        verticalAlignment: TextInput.AlignVCenter
        echoMode: fld.echo ? TextInput.Normal : TextInput.Password
        // No predictive text or suggestions for a secret.
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
        color: Tokens.textPrimary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
        clip: true
        onAccepted: fld.accepted()
    }
    Text {
        visible: input.text.length === 0
        anchors.fill: parent
        anchors.leftMargin: 8
        verticalAlignment: Text.AlignVCenter
        text: fld.placeholder
        elide: Text.ElideRight
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }
}
