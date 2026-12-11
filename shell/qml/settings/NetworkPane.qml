pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../lib/network.js" as N

// System Settings > Network: NetworkManager's services (Wi-Fi, Ethernet,
// VPNs and other connections) with a status dot, a Details sheet with the
// addresses, Connect/Disconnect for VPN connections, and "Advanced…", which
// opens nm-connection-editor. Read with `nmcli -t` while the pane shows.
// Nebula networks are left to the VPN pane.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var rows: []
    property bool loaded: false
    // uuid -> true while `nmcli connection up/down` runs.
    property var busy: ({})
    property string _devText: ""
    readonly property var nebulaDevices: Settings.nebulaNetworks.map(n => String(n.device || "")).filter(d => d !== "")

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

    onActiveChanged: if (!active)
        details.open = false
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
                root.rows = N.services(N.parseDevices(root._devText), N.parseConnections(conOut.text), root.nebulaDevices);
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

    component Value: Text {
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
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
                    visible: svc.modelData.dev !== null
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
            text: "Advanced…"
            onClicked: Quickshell.execDetached(N.advancedArgs())
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: root.nebulaDevices.length > 0
            ? "Services come from NetworkManager. Nebula networks are in VPN."
            : "Services come from NetworkManager."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }

    // Details: the addresses of one service, kept current while open.
    SettingsSheet {
        id: details
        parent: root.sheetHost
        property string rowId: ""
        property var detailRows: []
        onDismissed: open = false

        function show(r) {
            details.rowId = r.id;
            details.title = r.label;
            details.detailRows = N.detailRows(r.dev);
            details.open = true;
        }
        // The list refreshed: take the same service's new values.
        function follow() {
            var r = root.rows.filter(x => x.id === details.rowId)[0];
            if (r && r.dev)
                details.detailRows = N.detailRows(r.dev);
        }

        SettingsGroup {
            Repeater {
                model: details.detailRows
                delegate: SettingsRow {
                    id: dr
                    required property var modelData
                    required property int index
                    first: dr.index === 0
                    title: dr.modelData.label
                    Value {
                        text: dr.modelData.value
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: Tokens.setButtonHeight
            SettingsButton {
                anchors.right: parent.right
                text: "Done"
                prominent: true
                onClicked: details.open = false
            }
        }
    }
}
