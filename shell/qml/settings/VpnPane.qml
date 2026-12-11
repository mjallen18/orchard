pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../controlcentre"
import ".."
import "../lib/vpn.js" as V

// System Settings > VPN: each Nebula network from services.nebula.networks
// (Settings.nebulaNetworks), with its status and a switch that starts or
// stops nebula@<name>.service. Status is polled while the pane is shown.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    readonly property var networks: Settings.nebulaNetworks.filter(n => V.validName(n.name))

    spacing: Tokens.setSectionGap

    component Value: Text {
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }

    Repeater {
        model: root.networks
        delegate: SettingsGroup {
            id: net
            required property var modelData
            property string vpnState: "disconnected"
            property string since: ""
            property string addr: ""
            // The switch's wish while systemctl runs, so it moves at once.
            property string pending: ""
            readonly property bool connected: net.vpnState === "connected"

            function refresh() {
                if (!status.running)
                    status.running = true;
                if (net.connected && net.modelData.device !== "" && !addrProc.running)
                    addrProc.running = true;
            }

            Process {
                id: status
                command: V.statusArgs(net.modelData.name)
                stdout: StdioCollector {
                    id: statusOut
                    onStreamFinished: {
                        var s = V.parseShow(statusOut.text);
                        net.vpnState = s.state;
                        net.since = s.since;
                        if (!net.connected)
                            net.addr = "";
                        else if (net.modelData.device !== "" && !addrProc.running)
                            addrProc.running = true;
                    }
                }
            }
            Process {
                id: addrProc
                command: V.addrArgs(net.modelData.device)
                stdout: StdioCollector {
                    id: addrOut
                    onStreamFinished: net.addr = V.parseAddr(addrOut.text)
                }
            }
            Process {
                id: toggle
                onExited: (code, status) => {
                    if (code !== 0)
                        net.vpnState = "failed";
                    net.pending = "";
                    net.refresh();
                }
            }
            Timer {
                interval: 2000
                repeat: true
                triggeredOnStart: true
                running: root.active
                onTriggered: net.refresh()
            }

            SettingsRow {
                first: true
                height: Tokens.setRowHeight + 8
                title: net.modelData.name
                subtitle: net.pending === "start" ? "Connecting…"
                    : net.pending === "stop" ? "Disconnecting…"
                    : V.statusLabel(net.vpnState, net.addr)
                subtitleColor: net.connected && net.pending === "" ? Tokens.setConnectedDot
                    : net.vpnState === "failed" ? Tokens.errorColor : Tokens.textSecondary
                leading: SettingsTile {
                    glyph: "lock"
                    tint: "#0a84ff"
                }
                Value {
                    text: "Nebula"
                    anchors.verticalCenter: parent.verticalCenter
                }
                MacSwitch {
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: !toggle.running
                    checked: net.pending !== "" ? net.pending === "start" : (net.connected || net.vpnState === "connecting")
                    onToggled: {
                        var on = !checked;
                        net.pending = on ? "start" : "stop";
                        toggle.command = V.toggleArgs(net.modelData.name, on);
                        toggle.running = true;
                    }
                }
            }
            SettingsRow {
                visible: net.connected
                height: visible ? Tokens.setRowHeight : 0
                title: "Address"
                Value {
                    text: net.addr || "—"
                }
            }
            SettingsRow {
                visible: net.connected
                height: visible ? Tokens.setRowHeight : 0
                title: "Interface"
                Value {
                    text: net.modelData.device || "—"
                }
            }
            SettingsRow {
                visible: net.connected
                height: visible ? Tokens.setRowHeight : 0
                title: "Connected since"
                Value {
                    text: V.since(net.since, Qt.formatDate(new Date(), "yyyy-MM-dd"))
                }
            }
        }
    }

    SettingsGroup {
        visible: root.networks.length === 0
        SettingsRow {
            first: true
            title: "No VPN configurations"
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: root.networks.length === 0
            ? "Nebula networks set in services.nebula.networks in your NixOS configuration appear here."
            : "Networks come from services.nebula.networks in your NixOS configuration."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
}
