pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import ".."
import "../lib/ccmodel.js" as Model

// Paired devices of the default adapter; click connects / disconnects.
// Pairing new devices stays in blueman (pass 1).
Column {
    id: root

    property var adapter: null
    property var rows: []
    signal settingsRequested

    width: parent ? parent.width : 0

    function refresh() {
        var out = [];
        if (root.adapter) {
            // qmllint disable missing-property
            var devs = root.adapter.devices.values;
            // qmllint enable missing-property
            for (var i = 0; i < devs.length; i++) {
                if (devs[i].paired)
                    out.push({name: devs[i].name, connected: devs[i].connected, dev: devs[i]});
            }
        }
        out.sort(function (a, b) { return a.name < b.name ? -1 : a.name > b.name ? 1 : 0; });
        if (Model.rowsNeedRebuild(rows, out, ""))
            rows = out;
    }

    Component.onCompleted: refresh()
    onAdapterChanged: refresh()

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
            onCChanged: root.refresh()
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
            onClicked: {
                if (modelData.connected)
                    modelData.dev.disconnect();
                else
                    modelData.dev.connect();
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
