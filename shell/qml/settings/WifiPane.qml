pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Networking
import "../bar"
import "../controlcentre"
import ".."
import "../lib/icons.js" as Icons
import "../lib/ccmodel.js" as Model

// System Settings > Wi-Fi: the switch and current network (with Details),
// Known Networks (connect, auto-join, forget) and Other Networks (connect,
// password, "Other…" for a hidden network).
Column {
    id: root

    property bool active: false
    // services/Wifi (shell.qml), listing while this pane is shown.
    property var wifi: null
    readonly property var device: root.wifi ? root.wifi.device : null
    property var rows: []
    property string joining: ""
    property string failedName: ""
    property string menuFor: ""
    readonly property var sections: Model.splitNetworks(root.rows)
    readonly property var current: root.sections.known.length > 0 && root.sections.known[0].connected ? root.sections.known[0] : null

    spacing: Tokens.setSectionGap

    // Take the service's rows unless the network being joined (its
    // password field) must survive.
    function sync() {
        if (root.wifi && Model.rowsNeedRebuild(root.rows, root.wifi.rows, root.joining))
            root.rows = root.wifi.rows;
    }

    function connectRow(r) {
        root.failedName = "";
        root.menuFor = "";
        if (r.known || !r.secured) {
            r.net.connect();
            root.joining = "";
        } else {
            root.joining = r.name;
        }
    }

    onWifiChanged: sync()
    onJoiningChanged: sync()
    onActiveChanged: if (!active) {
        root.joining = "";
        root.menuFor = "";
        details.open = false;
        hidden.open = false;
    }
    Component.onCompleted: sync()

    Connections {
        target: root.wifi
        function onRowsChanged() { root.sync(); }
        function onJoined(name) {
            if (root.joining === name)
                root.joining = "";
        }
        function onFailed(name) { root.failedName = name; }
    }

    component SignalGlyphs: Row {
        id: sg
        required property var net
        spacing: 6
        Glyph {
            visible: sg.net.secured
            name: "lock"
            implicitSize: 13
            color: Tokens.textSecondary
            anchors.verticalCenter: parent.verticalCenter
        }
        Glyph {
            name: Icons.wifiIcon(true, true, sg.net.strength)
            implicitSize: 16
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // Wi-Fi switch and the current network.
    SettingsGroup {
        SettingsRow {
            first: true
            title: "Wi-Fi"
            leading: SettingsTile {
                glyph: "wifi-3"
            }
            MacSwitch {
                // qmllint disable missing-property
                checked: Networking.wifiEnabled
                onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                // qmllint enable missing-property
            }
        }
        SettingsRow {
            visible: root.current !== null
            height: visible ? Tokens.setRowHeight + 4 : 0
            title: root.current ? root.current.name : ""
            subtitle: "Connected"
            subtitleColor: Tokens.setConnectedDot
            leading: Item {}
            SignalGlyphs {
                net: root.current || ({ secured: false, strength: 0 })
                anchors.verticalCenter: parent.verticalCenter
            }
            SettingsButton {
                text: "Details…"
                onClicked: details.show(root.current)
            }
        }
    }

    // Known and Other networks share a delegate.
    component NetworkRow: Column {
        id: nr
        required property var modelData
        required property int index
        width: parent ? parent.width : 0

        SettingsRow {
            id: row
            first: nr.index === 0
            title: nr.modelData.name
            subtitle: nr.modelData.connecting ? "Connecting…"
                : root.failedName === nr.modelData.name ? "Couldn't join this network" : ""
            subtitleColor: root.failedName === nr.modelData.name ? Tokens.errorColor : Tokens.textSecondary
            leading: Item {}

            SettingsButton {
                visible: row.hovered && root.joining !== nr.modelData.name
                text: "Connect"
                anchors.verticalCenter: parent.verticalCenter
                onClicked: root.connectRow(nr.modelData)
            }
            SignalGlyphs {
                net: nr.modelData
                anchors.verticalCenter: parent.verticalCenter
            }
            // "…" menu: known networks only.
            Rectangle {
                visible: nr.modelData.known
                width: 22
                height: 22
                radius: 11
                color: more.containsMouse || root.menuFor === nr.modelData.name ? Tokens.setButtonFill : "transparent"
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    anchors.centerIn: parent
                    text: "•••"
                    color: Tokens.textPrimary
                    font.pixelSize: 7
                    font.letterSpacing: 1
                }
                MouseArea {
                    id: more
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.menuFor = root.menuFor === nr.modelData.name ? "" : nr.modelData.name
                }
            }
        }

        // The "…" menu, inline under the row.
        Column {
            visible: root.menuFor === nr.modelData.name
            width: parent.width
            Repeater {
                model: [
                    { label: "Network Settings…", act: "details" },
                    { label: "Forget This Network…", act: "forget" }
                ]
                delegate: SettingsRow {
                    required property var modelData
                    title: modelData.label
                    leading: Item {}
                    onClicked: {
                        root.menuFor = "";
                        if (modelData.act === "details")
                            details.show(nr.modelData);
                        else
                            forget.ask(nr.modelData);
                    }
                }
            }
        }

        // Password for a secured network not joined before.
        Item {
            visible: root.joining === nr.modelData.name
            width: parent.width
            height: visible ? Tokens.ccFieldHeight + 16 : 0

            SettingsField {
                id: psk
                x: Tokens.setRowPadX + Tokens.setRowTile + 10
                width: parent.width - x - joinBtn.width - cancelBtn.width - Tokens.setRowPadX - 16
                anchors.verticalCenter: parent.verticalCenter
                placeholder: "Password"
                secret: true
                onVisibleChanged: {
                    if (visible)
                        focusField();
                    else
                        text = "";
                }
                onAccepted: joinBtn.clicked()
            }
            SettingsButton {
                id: cancelBtn
                text: "Cancel"
                anchors.right: joinBtn.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                onClicked: root.joining = ""
            }
            SettingsButton {
                id: joinBtn
                text: "Join"
                prominent: true
                enabled: psk.text.length >= 8
                anchors.right: parent.right
                anchors.rightMargin: Tokens.setRowPadX
                anchors.verticalCenter: parent.verticalCenter
                onClicked: {
                    if (psk.text.length < 8)
                        return;
                    nr.modelData.net.connectWithPsk(psk.text);
                    psk.text = "";
                    root.joining = "";
                }
            }
        }
    }

    SettingsGroup {
        visible: root.sections.known.length > (root.current ? 1 : 0)
        title: "Known Networks"
        Repeater {
            model: root.sections.known.filter(function (r) {
                return !r.connected;
            })
            delegate: NetworkRow {}
        }
    }

    SettingsGroup {
        visible: root.device !== null
        title: "Other Networks"
        Repeater {
            model: root.sections.other
            delegate: NetworkRow {}
        }
        SettingsRow {
            first: root.sections.other.length === 0
            title: root.sections.other.length === 0 ? "Searching…" : ""
            subtitleColor: Tokens.textSecondary
            SettingsButton {
                text: "Other…"
                onClicked: hidden.show()
            }
        }
    }

    property var sheetHost: null
    WifiDetailsSheet {
        id: details
        parent: root.sheetHost
        device: root.device
        onForgetRequested: net => forget.ask(net)
    }
    WifiForgetSheet {
        id: forget
        parent: root.sheetHost
    }
    WifiHiddenSheet {
        id: hidden
        parent: root.sheetHost
    }
}
