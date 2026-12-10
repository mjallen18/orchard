pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import ".."
import "../lib/ccmodel.js" as Model

// Paired devices of the default adapter; click connects / disconnects.
// Pairing new devices happens in System Settings > Bluetooth.
Column {
    id: root

    property var adapter: null
    property var rows: []
    // address -> click time of a connect not yet resolved, and addresses
    // whose last connect failed (shown until the next click or close).
    property var pending: ({})
    property var failed: ({})
    signal settingsRequested

    function stateName(dev) {
        switch (dev.state) {
        case BluetoothDeviceState.Connecting: return "connecting";
        case BluetoothDeviceState.Disconnecting: return "disconnecting";
        case BluetoothDeviceState.Connected: return "connected";
        default: return "disconnected";
        }
    }

    function click(r) {
        var f = Object.assign({}, root.failed);
        delete f[r.address];
        root.failed = f;
        if (r.connected) {
            r.dev.disconnect();
        } else {
            var p = Object.assign({}, root.pending);
            p[r.address] = Date.now();
            root.pending = p;
            r.dev.connect();
        }
        root.refresh();
    }

    // Settles pending connects: connected, or failed (BlueZ gave up, e.g. the
    // device is off or out of range).
    function settle() {
        // qmllint disable missing-property
        var devs = root.adapter ? root.adapter.devices.values : [];
        // qmllint enable missing-property
        var p = Object.assign({}, root.pending), f = Object.assign({}, root.failed), now = Date.now();
        Object.keys(p).forEach(function (addr) {
            var d = devs.find(function (x) { return x.address === addr; });
            var out = d ? Model.resolvePending(d.connected, root.stateName(d), now - p[addr], 1500, 40000) : "failed";
            if (out === "wait")
                return;
            delete p[addr];
            if (out === "failed")
                f[addr] = true;
        });
        root.pending = p;
        root.failed = f;
        root.refresh();
    }

    width: parent ? parent.width : 0

    function refresh() {
        var out = [];
        if (root.adapter) {
            // qmllint disable missing-property
            var devs = root.adapter.devices.values;
            // qmllint enable missing-property
            for (var i = 0; i < devs.length; i++) {
                if (devs[i].paired) {
                    var st = Model.rowStatus(root.stateName(devs[i]), root.pending[devs[i].address] !== undefined,
                        root.failed[devs[i].address] === true);
                    out.push({name: devs[i].name, address: devs[i].address, connected: devs[i].connected,
                              status: st.status, subtitle: st.subtitle, dev: devs[i]});
                }
            }
        }
        out.sort(function (a, b) { return a.name < b.name ? -1 : a.name > b.name ? 1 : 0; });
        if (Model.rowsNeedRebuild(rows, out, ""))
            rows = out;
    }

    Component.onCompleted: refresh()
    onAdapterChanged: refresh()
    onVisibleChanged: if (!visible) {
        failed = {};
        refresh();
    }

    Timer {
        interval: 500
        repeat: true
        running: Object.keys(root.pending).length > 0
        onTriggered: root.settle()
    }

    Connections {
        target: root.adapter ? root.adapter.devices : null
        function onValuesChanged() { root.refresh(); }
    }

    Instantiator {
        model: root.adapter ? root.adapter.devices : null
        delegate: QtObject {
            id: watcher
            required property var modelData
            readonly property bool c: modelData.connected
            readonly property bool p: modelData.paired
            readonly property string n: modelData.name
            readonly property int s: modelData.state
            onSChanged: root.settle()
            onCChanged: root.settle()
            onPChanged: root.refresh()
            onNChanged: root.refresh()
        }
    }

    readonly property bool on: root.adapter !== null && root.adapter.enabled

    PickerHeader {
        title: "Bluetooth"
        checked: root.on
        switchEnabled: root.adapter !== null
        onToggled: root.adapter.enabled = !root.adapter.enabled
    }

    PickerSection {
        visible: root.on
        height: visible ? 24 : 0
        text: "Devices"
    }

    Text {
        visible: root.on && root.rows.length === 0
        width: parent.width
        height: visible ? Tokens.ccRowHeight : 0
        verticalAlignment: Text.AlignVCenter
        leftPadding: Tokens.menuItemPaddingX
        text: "No paired devices"
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.panelFontSize
    }

    Repeater {
        model: root.on ? root.rows : []

        delegate: PickerRow {
            id: row
            required property var modelData
            text: modelData.name
            iconName: "bluetooth-on"
            checked: modelData.connected
            subtitle: modelData.subtitle
            busy: modelData.status === "connecting" || modelData.status === "disconnecting"
            failed: modelData.status === "failed"
            onClicked: root.click(modelData)
        }
    }

    Item { width: 1; height: 4 }
    Rectangle {
        x: Tokens.menuItemPaddingX
        width: parent.width - Tokens.menuItemPaddingX * 2
        height: 1
        color: Tokens.separatorColor
    }
    Item { width: 1; height: 4 }

    PickerRow {
        text: "Bluetooth Settings…"
        onClicked: root.settingsRequested()
    }
}
