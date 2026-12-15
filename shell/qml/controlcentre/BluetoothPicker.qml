pragma ComponentBehavior: Bound
import QtQuick
import ".."
import "../lib/ccmodel.js" as Model

// Paired devices of the default adapter; click connects / disconnects.
// Pairing new devices happens in System Settings > Bluetooth.
Column {
    id: root

    // services/BluetoothDevices (shell.qml).
    property var bt: null
    readonly property var adapter: root.bt ? root.bt.adapter : null
    property var rows: []
    // address -> click time of a connect not yet resolved, and addresses
    // whose last connect failed (shown until the next click or close).
    property var pending: ({})
    property var failed: ({})
    signal settingsRequested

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
        var devs = root.bt ? root.bt.devices : [];
        var p = Object.assign({}, root.pending), f = Object.assign({}, root.failed), now = Date.now();
        Object.keys(p).forEach(function (addr) {
            var d = devs.find(function (x) { return x.address === addr; });
            var out = d ? Model.resolvePending(d.connected, d.state, now - p[addr], 1500, 40000) : "failed";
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
        var devs = root.bt ? root.bt.devices : [];
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i];
            if (d.paired) {
                var st = Model.rowStatus(d.state, root.pending[d.address] !== undefined,
                    root.failed[d.address] === true);
                out.push({name: d.name, address: d.address, connected: d.connected,
                          status: st.status, subtitle: st.subtitle, dev: d.dev});
            }
        }
        out.sort(function (a, b) { return a.name < b.name ? -1 : a.name > b.name ? 1 : 0; });
        if (Model.rowsNeedRebuild(rows, out, ""))
            rows = out;
    }

    Component.onCompleted: refresh()
    onBtChanged: refresh()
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

    // Any device change may settle a pending connect; settle() refreshes.
    Connections {
        target: root.bt
        function onDevicesChanged() { root.settle(); }
    }

    readonly property bool on: root.bt !== null && root.bt.on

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

    // Many paired devices scroll after about seven rows.
    Flickable {
        width: parent.width
        height: Math.min(btList.implicitHeight, (Tokens.ccRowHeight + 4) * 7.5)
        contentHeight: btList.implicitHeight
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: btList
            width: parent.width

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
