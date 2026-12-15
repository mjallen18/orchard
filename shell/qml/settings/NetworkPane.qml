pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import ".."
import "../lib/network.js" as N

// System Settings > Network: NetworkManager's services (Wi-Fi, Ethernet,
// VPNs and other connections) with a status dot and Connect/Disconnect for
// VPN connections. Details… is macOS's sheet with its own sidebar: the
// service's addresses and auto-connect, TCP/IP (DHCP, manual address), DNS
// servers and search domains, and Hardware (MAC address, MTU), written with
// `nmcli connection modify` and applied with `nmcli device reapply`.
// Forget deletes a saved connection; Import adds a WireGuard or OpenVPN
// configuration file. Read with `nmcli -t` while the pane shows; secrets
// are never read. Nebula networks are left to the VPN pane.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var rows: []
    property var conns: []
    property bool loaded: false
    // uuid -> true while `nmcli connection up/down` runs.
    property var busy: ({})
    property string _devText: ""
    readonly property var nebulaDevices: Machine.nebulaNetworks.map(n => String(n.device || "")).filter(d => d !== "")

    spacing: Tokens.setSectionGap

    function refresh() {
        if (!root.active || devices.running || connections.running)
            return;
        devices.running = true;
    }

    function toggle(row) {
        if (!row.uuid || root.busy[row.uuid])
            return;
        var b = Object.assign({}, root.busy);
        b[row.uuid] = true;
        root.busy = b;
        toggler.createObject(root, { uuid: row.uuid, command: N.toggleArgs(row.uuid, !row.connected), running: true });
    }

    onActiveChanged: if (!active) {
        details.open = false;
        forget.open = false;
        importSheet.open = false;
    }
    Component.onCompleted: refresh()

    // Devices first, then connections; the rows are built when both are in.
    Process {
        id: devices
        command: N.deviceArgs()
        stdout: StdioCollector {
            id: devOut
            onStreamFinished: {
                root._devText = devOut.text;
                connections.running = true;
            }
        }
    }
    Process {
        id: connections
        command: N.connectionArgs()
        stdout: StdioCollector {
            id: conOut
            onStreamFinished: {
                root.conns = N.parseConnections(conOut.text);
                root.rows = N.services(N.parseDevices(root._devText), root.conns, root.nebulaDevices);
                root.loaded = true;
                if (details.open)
                    details.follow();
            }
        }
    }
    Timer {
        interval: Tokens.networkPollMs
        repeat: true
        running: root.active
        onTriggered: root.refresh()
    }
    Component {
        id: toggler
        Process {
            id: tp
            property string uuid: ""
            onExited: {
                var b = Object.assign({}, root.busy);
                delete b[tp.uuid];
                root.busy = b;
                root.refresh();
                tp.destroy();
            }
        }
    }

    component Caption: Text {
        width: parent ? parent.width : 0
        wrapMode: Text.Wrap
        leftPadding: 4
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }

    SettingsGroup {
        Repeater {
            model: root.rows
            delegate: SettingsRow {
                id: svc
                required property var modelData
                required property int index
                readonly property var tile: N.tileFor(svc.modelData.kind)
                first: svc.index === 0
                height: Tokens.setRowHeight + 8
                title: svc.modelData.label
                // Rich text for the coloured dot; the status words are ours.
                subtitle: "<font color=\"" + N.dotColor(svc.modelData.dot) + "\">●</font> " + svc.modelData.status
                leading: SettingsTile {
                    glyph: svc.tile.glyph
                    tint: svc.tile.tint
                }
                SettingsButton {
                    visible: svc.modelData.uuid !== "" && svc.modelData.kind === "vpn"
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: !root.busy[svc.modelData.uuid]
                    text: svc.modelData.connected ? "Disconnect" : "Connect"
                    onClicked: root.toggle(svc.modelData)
                }
                SettingsButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Details…"
                    onClicked: details.show(svc.modelData)
                }
            }
        }
        SettingsRow {
            visible: root.loaded && root.rows.length === 0
            height: visible ? Tokens.setRowHeight : 0
            first: true
            title: "No network services"
        }
        SettingsRow {
            visible: !root.loaded
            height: visible ? Tokens.setRowHeight : 0
            first: true
            title: "Reading network services…"
        }
    }

    Item {
        width: parent.width
        height: Tokens.setButtonHeight
        SettingsButton {
            anchors.right: parent.right
            text: "Import VPN Configuration…"
            onClicked: importSheet.show()
        }
    }

    Caption {
        text: root.nebulaDevices.length > 0
            ? "Services come from NetworkManager. Nebula networks are in VPN."
            : "Services come from NetworkManager."
    }

    NetworkDetailsSheet {
        id: details
        parent: root.sheetHost
        rows: root.rows
        conns: root.conns
        onApplied: root.refresh()
        onForgetRequested: (uuid, name) => forget.ask(uuid, name)
    }
    NetworkForgetSheet {
        id: forget
        parent: root.sheetHost
        onForgotten: {
            details.open = false;
            root.refresh();
        }
    }
    NetworkImportSheet {
        id: importSheet
        parent: root.sheetHost
        onImported: root.refresh()
    }
}
