pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import ".."
import "../controlcentre"
import "../lib/settings.js" as St

// The details sheet of System Settings > Wi-Fi (also "Network Settings…"):
// auto-join, IP address and router of a network. WifiPane.qml owns it.
SettingsSheet {
    id: details

    // The Wi-Fi device (services/Wifi.qml's), for the address lookup.
    property var device: null
    // Forget This Network… was pressed: the pane asks for confirmation.
    signal forgetRequested(var net)

    property var net: null
    property string ip: "—"
    property string router: "—"
    property var autojoin: null
    title: details.net ? details.net.name : ""
    onDismissed: open = false

    function show(r) {
        details.net = r;
        details.ip = "—";
        details.router = "—";
        details.autojoin = null;
        details.open = true;
        if (r && r.connected && details.device) {
            detailsProc.command = St.detailsArgs(details.device.name);
            detailsProc.running = true;
        }
        if (r) {
            autoRead.command = St.autoconnectReadArgs(r.name);
            autoRead.running = true;
        }
    }

    Process {
        id: detailsProc
        stdout: StdioCollector {
            id: detailsOut
            onStreamFinished: {
                var d = St.parseDeviceShow(detailsOut.text);
                details.ip = d.ip;
                details.router = d.router;
            }
        }
    }
    Process {
        id: autoRead
        stdout: StdioCollector {
            id: autoOut
            onStreamFinished: details.autojoin = St.parseAutoconnect(autoOut.text)
        }
    }
    Process {
        id: autoSet
    }

    SettingsGroup {
        SettingsRow {
            first: true
            title: "Automatically join this network"
            MacSwitch {
                enabled: details.autojoin !== null
                opacity: enabled ? 1 : 0.4
                checked: details.autojoin === true
                onToggled: {
                    details.autojoin = !details.autojoin;
                    autoSet.command = St.autoconnectSetArgs(details.net.name, details.autojoin);
                    autoSet.running = true;
                }
            }
        }
        SettingsRow {
            visible: details.net !== null && details.net.connected
            height: visible ? Tokens.setRowHeight : 0
            title: "IP address"
            Text {
                text: details.ip
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setFontSize
            }
        }
        SettingsRow {
            visible: details.net !== null && details.net.connected
            height: visible ? Tokens.setRowHeight : 0
            title: "Router"
            Text {
                text: details.router
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setFontSize
            }
        }
    }

    Item {
        width: parent.width
        height: Tokens.setButtonHeight
        SettingsButton {
            text: "Forget This Network…"
            destructive: true
            onClicked: {
                details.open = false;
                details.forgetRequested(details.net);
            }
        }
        SettingsButton {
            anchors.right: parent.right
            text: "Done"
            prominent: true
            onClicked: details.open = false
        }
    }
}
