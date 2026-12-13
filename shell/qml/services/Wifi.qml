pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Networking
import "../lib/ccmodel.js" as Model

// The first Wi-Fi device and its networks, shared by the menu bar, the
// Control Centre (tile and Wi-Fi picker) and System Settings > Wi-Fi; the
// lock and login screens run their own. Connected name and strength are always kept;
// the network list (`rows`) is built only while a view lists it
// (`listing`), and the device scans only while one shows it (`scanning`).
Item {
    id: root

    visible: false

    property bool listing: false
    property bool scanning: false

    // qmllint disable missing-property
    readonly property var device: {
        var ds = Networking.devices.values;
        for (var i = 0; i < ds.length; i++)
            if (ds[i].type === DeviceType.Wifi)
                return ds[i];
        return null;
    }
    // qmllint enable missing-property
    readonly property bool present: root.device !== null

    // The connected network's name ("" = none) and signal strength (0..1).
    property string connectedName: ""
    property real strength: 0
    readonly property bool connected: root.connectedName !== ""

    // Sorted rows (ccmodel.sortNetworks) while `listing`: name, known,
    // connected, connecting, status/subtitle (ccmodel.rowStatus), strength,
    // secured, and `net` (the Quickshell network, to connect / forget).
    // Replaced only when what a view shows changes (ccmodel.rowsNeedRebuild).
    property var rows: []

    // A network the user asked to join failed / connected.
    signal failed(string name)
    signal joined(string name)

    function refresh() {
        var name = "";
        var strength = 0;
        var out = [];
        if (root.device) {
            // qmllint disable missing-property
            var nets = root.device.networks.values;
            // qmllint enable missing-property
            for (var i = 0; i < nets.length; i++) {
                var n = nets[i];
                if (n.connected) {
                    name = n.name;
                    strength = Math.max(strength, n.signalStrength);
                }
                if (!root.listing)
                    continue;
                var st = Model.rowStatus(
                    n.state === ConnectionState.Connecting ? "connecting"
                        : n.state === ConnectionState.Disconnecting ? "disconnecting"
                        : n.connected ? "connected" : "disconnected",
                    false, false);
                out.push({
                    status: st.status,
                    subtitle: st.subtitle,
                    name: n.name,
                    known: n.known,
                    connected: n.connected,
                    connecting: n.state === ConnectionState.Connecting,
                    strength: n.signalStrength,
                    secured: n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe,
                    net: n
                });
            }
        }
        root.connectedName = name;
        root.strength = strength;
        var next = Model.sortNetworks(out);
        if (Model.rowsNeedRebuild(root.rows, next, ""))
            root.rows = next;
    }

    Component.onCompleted: refresh()
    onDeviceChanged: refresh()
    onListingChanged: refresh()

    // Only while scanning, so the lock and login screens' own instances
    // leave the scanner alone.
    Binding {
        target: root.device
        property: "scannerEnabled"
        value: true
        when: root.device !== null && root.scanning
    }

    Connections {
        target: root.device ? root.device.networks : null
        function onValuesChanged() { root.refresh(); }
    }

    // One watcher per network so state changes refresh. Name, known and
    // state only matter to the list, but are cheap to watch.
    Instantiator {
        model: root.device ? root.device.networks : null
        delegate: QtObject {
            id: watcher
            required property var modelData
            readonly property bool c: modelData.connected
            readonly property bool k: modelData.known
            readonly property real s: modelData.signalStrength
            readonly property string n: modelData.name
            readonly property int st: modelData.state
            onCChanged: {
                if (c)
                    root.joined(modelData.name);
                root.refresh();
            }
            onKChanged: root.refresh()
            onSChanged: root.refresh()
            onNChanged: root.refresh()
            onStChanged: root.refresh()
            property Connections failures: Connections {
                target: watcher.modelData
                function onConnectionFailed(reason) { root.failed(watcher.modelData.name); }
            }
        }
    }
}
