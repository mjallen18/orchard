pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import ".."
import "../lib/settings.js" as St

// Wi-Fi > Other…: join a hidden network. The password goes to nmcli on
// stdin. WifiPane.qml owns it.
SettingsSheet {
    id: hidden

    title: "Find and join a Wi-Fi network."
    property string error: ""
    onDismissed: close()

    function show() {
        hidden.error = "";
        ssid.text = "";
        pass.text = "";
        hidden.open = true;
        ssid.focusField();
    }
    function close() {
        pass.text = "";
        hidden.open = false;
    }

    Process {
        id: hiddenProc
        stdinEnabled: true
        property string secret: ""
        onStarted: {
            write(hiddenProc.secret + "\n");
            hiddenProc.secret = "";
        }
        onExited: (code, status) => {
            if (code === 0)
                hidden.close();
            else
                hidden.error = "Couldn't join “" + ssid.text + "”.";
        }
    }

    SettingsField {
        id: ssid
        placeholder: "Network Name"
    }
    SettingsField {
        id: pass
        placeholder: "Password (leave empty for an open network)"
        secret: true
        onAccepted: joinHidden.clicked()
    }
    Text {
        visible: hidden.error !== ""
        width: parent.width
        text: hidden.error
        color: Tokens.errorColor
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
    Row {
        anchors.right: parent.right
        spacing: 8
        SettingsButton {
            text: "Cancel"
            onClicked: hidden.close()
        }
        SettingsButton {
            id: joinHidden
            text: "Join"
            prominent: true
            enabled: ssid.text.trim().length > 0 && !hiddenProc.running
            onClicked: {
                var args = St.hiddenJoinArgs(ssid.text);
                if (args.length === 0)
                    return;
                hidden.error = "";
                hiddenProc.secret = pass.text;
                pass.text = "";
                hiddenProc.command = args;
                hiddenProc.running = true;
            }
        }
    }
}
