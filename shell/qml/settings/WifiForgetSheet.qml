pragma ComponentBehavior: Bound
import QtQuick
import ".."

// Confirmation for forgetting a Wi-Fi network. WifiPane.qml owns it.
SettingsSheet {
    id: forget

    property var net: null
    title: forget.net ? "Forget Wi-Fi network “" + forget.net.name + "”?" : ""
    onDismissed: open = false

    function ask(r) {
        forget.net = r;
        forget.open = true;
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        text: "This computer will no longer join this network automatically."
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
                if (forget.net)
                    forget.net.net.forget();
                forget.open = false;
            }
        }
    }
}
