pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import ".."
import "../lib/network.js" as N

// Network > Import VPN Configuration…: adds a WireGuard (.conf) or OpenVPN
// (.ovpn) file with `nmcli connection import`. NetworkPane.qml owns it.
SettingsSheet {
    id: importSheet

    title: "Import VPN Configuration"
    onDismissed: open = false

    // The file was imported: the pane reads the services again.
    signal imported

    property string path: ""
    property string error: ""
    readonly property string home: Quickshell.env("HOME")
    readonly property var folders: [
        { label: "Downloads", dir: importSheet.home + "/Downloads" },
        { label: "Documents", dir: importSheet.home + "/Documents" },
        { label: "Home", dir: importSheet.home }
    ]

    function show() {
        importSheet.path = "";
        importSheet.error = "";
        importSheet.open = true;
    }

    Process {
        id: importer
        stderr: StdioCollector {
            id: importErr
        }
        onExited: (code, exitStatus) => {
            if (code !== 0) {
                importSheet.error = importErr.text.trim().split("\n")[0] || "NetworkManager could not import this file.";
                return;
            }
            importSheet.open = false;
            importSheet.imported();
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        text: "Choose a WireGuard (.conf) or OpenVPN (.ovpn) file. It becomes a VPN in this list; NetworkManager keeps its keys."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }

    SettingsGroup {
        Repeater {
            model: importSheet.folders
            delegate: Repeater {
                id: folderRep
                required property var modelData
                model: FolderListModel {
                    folder: "file://" + folderRep.modelData.dir
                    nameFilters: ["*.conf", "*.ovpn", "*.CONF", "*.OVPN"]
                    showDirs: false
                    showHidden: false
                }
                delegate: SettingsRow {
                    id: fileRow
                    required property string filePath
                    required property string fileName
                    title: fileRow.fileName
                    subtitle: folderRep.modelData.label
                    height: Tokens.setRowHeight + 6
                    SettingsButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: importSheet.path === fileRow.filePath ? "Chosen" : "Choose"
                        prominent: importSheet.path === fileRow.filePath
                        onClicked: importSheet.path = fileRow.filePath
                    }
                }
            }
        }
    }

    SettingsField {
        text: importSheet.path
        placeholder: "Or type the file's full path"
        onTextChanged: if (text !== importSheet.path) importSheet.path = text
    }

    Text {
        visible: importSheet.error !== ""
        width: parent.width
        wrapMode: Text.Wrap
        text: importSheet.error
        color: Tokens.errorColor
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }

    Row {
        anchors.right: parent.right
        spacing: 8
        SettingsButton {
            text: "Cancel"
            onClicked: importSheet.open = false
        }
        SettingsButton {
            text: "Import"
            prominent: true
            enabled: N.importArgs(importSheet.path).length > 0 && !importer.running
            onClicked: {
                importSheet.error = "";
                importer.command = N.importArgs(importSheet.path);
                importer.running = true;
            }
        }
    }
}
