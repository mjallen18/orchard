pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../bar"
import "../controlcentre"
import ".."
import "../lib/settings.js" as St

// System Settings > Bluetooth: the switch, My Devices (connect, disconnect,
// forget) and Nearby Devices (pair and connect). While the pane is on screen
// the adapter scans and is discoverable, as macOS does.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    // qmllint disable missing-property
    readonly property var adapter: Bluetooth.defaultAdapter
    // qmllint enable missing-property
    readonly property bool on: root.adapter !== null && root.adapter.enabled
    property var devices: []
    // Addresses being paired from here: once paired, trust and connect.
    property var pairingFrom: ({})
    property string menuFor: ""
    readonly property var sections: St.btSections(root.devices)

    spacing: Tokens.setSectionGap

    function stateName(d) {
        switch (d.state) {
        case BluetoothDeviceState.Connecting:
            return "connecting";
        case BluetoothDeviceState.Disconnecting:
            return "disconnecting";
        case BluetoothDeviceState.Connected:
            return "connected";
        default:
            return "disconnected";
        }
    }

    function refresh() {
        var out = [];
        if (root.adapter) {
            // qmllint disable missing-property
            var ds = root.adapter.devices.values;
            // qmllint enable missing-property
            for (var i = 0; i < ds.length; i++) {
                var d = ds[i];
                out.push({
                    name: d.name || d.deviceName || "",
                    address: d.address,
                    paired: d.paired,
                    connected: d.connected,
                    pairing: d.pairing,
                    state: root.stateName(d),
                    battery: d.batteryAvailable ? d.battery : -1,
                    icon: d.icon,
                    dev: d
                });
            }
        }
        root.devices = out;
    }

    function pair(r) {
        var p = Object.assign({}, root.pairingFrom);
        p[r.address] = true;
        root.pairingFrom = p;
        r.dev.pair();
    }

    function afterPair(dev) {
        if (!root.pairingFrom[dev.address])
            return;
        var p = Object.assign({}, root.pairingFrom);
        delete p[dev.address];
        root.pairingFrom = p;
        dev.trusted = true;
        dev.connect();
    }

    onAdapterChanged: refresh()
    Component.onCompleted: refresh()
    onActiveChanged: if (!active)
        root.menuFor = ""

    Binding {
        target: root.adapter
        property: "discovering"
        value: root.active && root.on
        when: root.adapter !== null
    }
    Binding {
        target: root.adapter
        property: "discoverable"
        value: root.active && root.on
        when: root.adapter !== null
    }

    Connections {
        target: root.adapter ? root.adapter.devices : null
        function onValuesChanged() {
            root.refresh();
        }
    }

    Instantiator {
        model: root.adapter ? root.adapter.devices : null
        delegate: QtObject {
            required property var modelData
            readonly property bool p: modelData.paired
            readonly property bool c: modelData.connected
            readonly property bool pr: modelData.pairing
            readonly property int st: modelData.state
            readonly property string n: modelData.name
            readonly property real b: modelData.battery
            onPChanged: {
                if (p)
                    root.afterPair(modelData);
                root.refresh();
            }
            onCChanged: root.refresh()
            onPrChanged: root.refresh()
            onStChanged: root.refresh()
            onNChanged: root.refresh()
            onBChanged: root.refresh()
        }
    }

    component DeviceIcon: Item {
        id: di
        required property var dev
        readonly property string slot: St.deviceSlot(di.dev.icon)
        width: Tokens.setRowTile
        height: Tokens.setRowTile
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Tokens.setButtonFill
        }
        Glyph {
            anchors.centerIn: parent
            implicitSize: 16
            name: di.slot
            source: di.slot !== "" ? Qt.resolvedUrl("../icons/" + di.slot + ".svg") : Quickshell.iconPath(di.dev.icon + "-symbolic", "bluetooth")
        }
    }

    SettingsGroup {
        SettingsRow {
            first: true
            title: "Bluetooth"
            leading: SettingsTile {
                glyph: "bluetooth-on"
            }
            MacSwitch {
                enabled: root.adapter !== null
                checked: root.on
                onToggled: root.adapter.enabled = !root.adapter.enabled
            }
        }
    }

    Text {
        visible: root.on
        width: parent.width
        topPadding: -Tokens.setSectionGap + 6
        wrapMode: Text.Wrap
        text: "This computer is discoverable as “" + (root.adapter ? root.adapter.name : "") + "” while Bluetooth settings are open."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
        leftPadding: 4
    }

    SettingsGroup {
        visible: root.on && root.sections.mine.length > 0
        title: "My Devices"
        Repeater {
            model: root.sections.mine
            delegate: Column {
                id: mineRow
                required property var modelData
                required property int index
                width: parent ? parent.width : 0

                SettingsRow {
                    id: row
                    first: mineRow.index === 0
                    title: mineRow.modelData.name
                    subtitle: [St.btStatus(mineRow.modelData), St.batteryLabel(mineRow.modelData.battery)].filter(function (s) {
                        return s !== "";
                    }).join(" · ")
                    subtitleColor: mineRow.modelData.connected ? Tokens.setConnectedDot : Tokens.textSecondary
                    leading: DeviceIcon {
                        dev: mineRow.modelData
                    }
                    SettingsButton {
                        visible: row.hovered
                        anchors.verticalCenter: parent.verticalCenter
                        text: mineRow.modelData.connected ? "Disconnect" : "Connect"
                        onClicked: mineRow.modelData.connected ? mineRow.modelData.dev.disconnect() : mineRow.modelData.dev.connect()
                    }
                    // (i): device options.
                    Rectangle {
                        width: 20
                        height: 20
                        radius: 10
                        anchors.verticalCenter: parent.verticalCenter
                        color: "transparent"
                        border.width: 1.5
                        border.color: Tokens.textSecondary
                        Text {
                            anchors.centerIn: parent
                            text: "i"
                            color: Tokens.textSecondary
                            font.family: Tokens.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.menuFor = root.menuFor === mineRow.modelData.address ? "" : mineRow.modelData.address
                        }
                    }
                }

                SettingsRow {
                    visible: root.menuFor === mineRow.modelData.address
                    height: visible ? Tokens.setRowHeight : 0
                    title: "Forget This Device…"
                    leading: Item {}
                    onClicked: {
                        root.menuFor = "";
                        forget.ask(mineRow.modelData);
                    }
                }
            }
        }
    }

    SettingsGroup {
        visible: root.on
        title: "Nearby Devices"
        Repeater {
            model: root.sections.nearby
            delegate: SettingsRow {
                id: near
                required property var modelData
                required property int index
                first: near.index === 0
                title: near.modelData.name
                subtitle: St.btStatus(near.modelData)
                leading: DeviceIcon {
                    dev: near.modelData
                }
                SettingsButton {
                    visible: near.hovered || near.modelData.pairing
                    enabled: !near.modelData.pairing
                    text: near.modelData.pairing ? "Connecting…" : "Connect"
                    onClicked: root.pair(near.modelData)
                }
            }
        }
        SettingsRow {
            visible: root.sections.nearby.length === 0
            height: visible ? Tokens.setRowHeight : 0
            first: true
            title: "Searching…"
        }
    }

    SettingsSheet {
        id: forget
        parent: root.sheetHost
        property var dev: null
        title: forget.dev ? "Forget “" + forget.dev.name + "”?" : ""
        onDismissed: open = false

        function ask(r) {
            forget.dev = r;
            forget.open = true;
        }

        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: "You will need to pair it again before using it with this computer."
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
                text: "Forget Device"
                prominent: true
                onClicked: {
                    if (forget.dev)
                        forget.dev.dev.forget();
                    forget.open = false;
                }
            }
        }
    }
}
