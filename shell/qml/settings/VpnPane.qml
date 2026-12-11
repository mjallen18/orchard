pragma ComponentBehavior: Bound
import QtQuick
import "../controlcentre"
import ".."
import "../lib/vpn.js" as V

// System Settings > VPN: each Nebula network from services.nebula.networks
// (Settings.nebulaNetworks), with its status and a switch that starts or
// stops nebula@<name>.service. State and toggling live in the shared
// services/Vpn.qml, which polls while this pane is shown.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    // services/Vpn.qml (shell.qml passes it in through SettingsWindow).
    property var vpn: null
    readonly property var networks: root.vpn ? root.vpn.networks : []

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
            readonly property string name: net.modelData.name
            readonly property string vpnState: root.vpn ? root.vpn.stateOf(net.name) : "disconnected"
            readonly property bool connected: net.vpnState === "connected"
            readonly property string addr: root.vpn ? root.vpn.addrOf(net.name) : ""

            SettingsRow {
                first: true
                height: Tokens.setRowHeight + 8
                title: net.name
                subtitle: V.statusLabel(net.vpnState, net.addr)
                subtitleColor: net.connected ? Tokens.setConnectedDot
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
                    enabled: root.vpn !== null && !root.vpn.busy(net.name)
                    checked: V.isOn(net.vpnState)
                    onToggled: root.vpn.toggle(net.name, !checked)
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
                    text: V.since(root.vpn ? root.vpn.sinceOf(net.name) : "", Qt.formatDate(new Date(), "yyyy-MM-dd"))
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
