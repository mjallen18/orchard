pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../lib/network.js" as N

// Confirmation for deleting a saved NetworkManager connection (Network >
// Details… > Forget Connection…). NetworkPane.qml owns it.
SettingsSheet {
    id: forget

    // The connection was deleted: the pane closes Details and reads again.
    signal forgotten

    property string uuid: ""
    property string name: ""
    title: "Forget “" + forget.name + "”?"
    onDismissed: open = false

    function ask(uuid, name) {
        forget.uuid = uuid;
        forget.name = name;
        forget.open = true;
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        text: "Its saved settings are deleted from this computer. You will need to set it up again to use it."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }
    Row {
        anchors.right: parent.right
        spacing: 8
        SettingsButton {
            text: "Cancel"
            onClicked: forget.open = false
        }
        SettingsButton {
            text: "Forget"
            prominent: true
            onClicked: {
                Quickshell.execDetached(N.deleteArgs(forget.uuid));
                forget.open = false;
                forget.forgotten();
            }
        }
    }
}
