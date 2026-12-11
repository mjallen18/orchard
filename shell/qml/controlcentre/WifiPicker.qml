pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Networking
import ".."
import "../lib/icons.js" as Icons
import "../lib/ccmodel.js" as Model

// Network list for the first Wi-Fi device. Known/open networks join on click;
// secured unknown ones expand an inline password field.
Column {
    id: root

    property var device: null
    property var rows: []
    property string expandedName: ""
    property string failedName: ""
    // Secrets are cleared from every field once an attempt has resolved.
    signal clearSecrets
    signal settingsRequested

    width: parent ? parent.width : 0

    function refresh() {
        var out = [];
        if (root.device) {
            // The linter cannot resolve ObjectModel.values on this model type.
            // qmllint disable missing-property
            var nets = root.device.networks.values;
            // qmllint enable missing-property
            for (var i = 0; i < nets.length; i++) {
                var n = nets[i];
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
                    strength: n.signalStrength,
                    secured: n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe,
                    net: n
                });
            }
        }
        var next = Model.sortNetworks(out);
        // Replacing the model would destroy an open password field.
        if (Model.rowsNeedRebuild(rows, next, expandedName))
            rows = next;
    }

    function noteFailure(name) {
        failedName = name;
        expandedName = name;
        clearSecrets();
    }

    Component.onCompleted: refresh()
    onDeviceChanged: refresh()
    // Catch up on changes skipped while a password field was open.
    onExpandedNameChanged: refresh()
    onVisibleChanged: if (!visible) {
        showOther = false;
        expandedName = "";
        failedName = "";
        clearSecrets();
    }

    // Only scan while the list is on screen.
    Binding {
        target: root.device
        property: "scannerEnabled"
        value: root.visible
        when: root.device !== null
    }

    Connections {
        target: root.device ? root.device.networks : null
        function onValuesChanged() { root.refresh(); }
    }

    Instantiator {
        model: root.device ? root.device.networks : null
        delegate: QtObject {
            id: watcher
            required property var modelData
            readonly property bool c: modelData.connected
            readonly property bool k: modelData.known
            readonly property real s: modelData.signalStrength
            readonly property string n: modelData.name
            onCChanged: {
                if (c) {
                    root.failedName = "";
                    root.expandedName = "";
                    root.clearSecrets();
                }
                root.refresh();
            }
            onKChanged: root.refresh()
            onSChanged: root.refresh()
            onNChanged: root.refresh()
            readonly property int st: modelData.state
            onStChanged: root.refresh()
            property Connections failures: Connections {
                target: watcher.modelData
                function onConnectionFailed(reason) { root.noteFailure(watcher.modelData.name); }
            }
        }
    }

    readonly property var sections: Model.splitNetworks(rows)
    // macOS keeps "Other Networks" folded until asked.
    property bool showOther: false

    PickerHeader {
        title: "Wi-Fi"
        checked: Networking.wifiEnabled
        switchEnabled: Networking.wifiHardwareEnabled
        onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
    }

    Text {
        visible: Networking.wifiEnabled && root.rows.length === 0
        width: parent.width
        height: visible ? Tokens.ccRowHeight : 0
        verticalAlignment: Text.AlignVCenter
        leftPadding: Tokens.menuItemPaddingX
        text: "No networks"
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.panelFontSize
    }

    PickerSection {
        visible: Networking.wifiEnabled && root.sections.known.length > 0
        height: visible ? 24 : 0
        text: "Known Networks"
    }
    Repeater {
        model: Networking.wifiEnabled ? root.sections.known : []
        delegate: network
    }

    PickerSection {
        visible: Networking.wifiEnabled && root.sections.other.length > 0
        height: visible ? 24 : 0
        text: "Other Networks"
        collapsible: true
        expanded: root.showOther
        onClicked: root.showOther = !root.showOther
    }
    // Busy places list dozens of networks: scroll after about seven rows so
    // the Control Centre stays on screen.
    Flickable {
        width: parent.width
        height: Math.min(otherColumn.implicitHeight, (Tokens.ccRowHeight + 4) * 7.5)
        contentHeight: otherColumn.implicitHeight
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: otherColumn
            width: parent.width

            Repeater {
                model: Networking.wifiEnabled && root.showOther ? root.sections.other : []
                delegate: network
            }
        }
    }

    Component {
        id: network

        Column {
            id: entry
            required property var modelData
            readonly property bool open: root.expandedName === modelData.name

            width: root.width

            PickerRow {
                text: entry.modelData.name
                iconName: Icons.wifiIcon(true, true, entry.modelData.strength)
                trailingIcon: entry.modelData.secured && !entry.modelData.known ? "lock" : ""
                checked: entry.modelData.connected
                subtitle: entry.modelData.subtitle
                busy: entry.modelData.status !== ""
                onClicked: {
                    var n = entry.modelData;
                    root.failedName = "";
                    if (n.connected) {
                        n.net.disconnect();
                    } else if (n.known || !n.secured) {
                        n.net.connect();
                    } else {
                        root.expandedName = entry.open ? "" : n.name;
                    }
                }
            }

            Item {
                visible: entry.open
                width: parent.width
                height: visible ? Tokens.ccFieldHeight + Tokens.ccSpacing / 2 : 0

                Rectangle {
                    x: Tokens.menuItemPaddingX
                    width: parent.width - Tokens.menuItemPaddingX * 2
                    height: Tokens.ccFieldHeight
                    radius: Tokens.barItemRadius
                    color: Tokens.ccFieldFill

                    TextInput {
                        id: psk
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.menuItemPaddingX
                        anchors.rightMargin: Tokens.menuItemPaddingX
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: Tokens.textPrimary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.panelFontSize
                        clip: true
                        focus: entry.open
                        onVisibleChanged: if (visible) forceActiveFocus()
                        // Never log or persist `text`; it is cleared once the attempt resolves.
                        onAccepted: if (text.length > 0) entry.modelData.net.connectWithPsk(text)

                        Connections {
                            target: root
                            function onClearSecrets() { psk.text = ""; }
                        }
                    }

                    Text {
                        visible: psk.text.length === 0
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.menuItemPaddingX
                        verticalAlignment: Text.AlignVCenter
                        text: "Password"
                        color: Tokens.textSecondary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.panelFontSize
                    }
                }
            }

            Text {
                visible: root.failedName === entry.modelData.name
                width: parent.width
                height: visible ? Tokens.ccRowHeight - 6 : 0
                leftPadding: Tokens.menuItemPaddingX
                verticalAlignment: Text.AlignVCenter
                text: "Couldn't join \"" + entry.modelData.name + "\""
                color: Tokens.errorColor
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.ccTileSubtitleSize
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
        text: "Wi-Fi Settings…"
        onClicked: root.settingsRequested()
    }
}
