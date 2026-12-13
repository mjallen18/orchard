pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Bluetooth

// The default Bluetooth adapter and its devices, shared by the menu bar,
// the Control Centre (tile and picker) and System Settings > Bluetooth.
// (Not "Bluetooth": that would hide Quickshell's Bluetooth singleton.)
Item {
    id: root

    visible: false

    // System Settings > Bluetooth is on screen: scan and be discoverable,
    // as macOS does.
    property bool discovering: false

    // qmllint disable missing-property
    readonly property var adapter: Bluetooth.defaultAdapter
    // qmllint enable missing-property
    readonly property bool present: root.adapter !== null
    readonly property bool on: root.present && root.adapter.enabled

    // Every device: name, address, paired, connected, pairing, state
    // (stateName), battery (0..1, -1 = unknown), icon, and `dev` (the
    // Quickshell device, to connect / pair / forget).
    property var devices: []
    readonly property var connectedNames: root.devices.filter(d => d.connected).map(d => d.name)

    // A device finished pairing (the pane then trusts and connects it).
    signal paired(var dev)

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

    onAdapterChanged: refresh()
    Component.onCompleted: refresh()

    // Only while discovering, so nothing else's scan is stopped meanwhile.
    Binding {
        target: root.adapter
        property: "discovering"
        value: true
        when: root.on && root.discovering
    }
    Binding {
        target: root.adapter
        property: "discoverable"
        value: true
        when: root.on && root.discovering
    }

    Connections {
        target: root.adapter ? root.adapter.devices : null
        function onValuesChanged() { root.refresh(); }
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
                    root.paired(modelData);
                root.refresh();
            }
            onCChanged: root.refresh()
            onPrChanged: root.refresh()
            onStChanged: root.refresh()
            onNChanged: root.refresh()
            onBChanged: root.refresh()
        }
    }
}
