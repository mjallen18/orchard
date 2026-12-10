pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "../bar"
import "../controlcentre"
import ".."
import "../lib/icons.js" as Icons
import "../lib/ccmodel.js" as Model
import "../lib/settings.js" as St

// System Settings > Wi-Fi: the switch and current network (with Details),
// Known Networks (connect, auto-join, forget) and Other Networks (connect,
// password, "Other…" for a hidden network).
Column {
    id: root

    property bool active: false
    // qmllint disable missing-property
    readonly property var device: {
        var ds = Networking.devices.values;
        for (var i = 0; i < ds.length; i++)
            if (ds[i].type === DeviceType.Wifi)
                return ds[i];
        return null;
    }
    // qmllint enable missing-property
    property var rows: []
    property string joining: ""
    property string failedName: ""
    property string menuFor: ""
    readonly property var sections: Model.splitNetworks(root.rows)
    readonly property var current: root.sections.known.length > 0 && root.sections.known[0].connected ? root.sections.known[0] : null

    spacing: Tokens.setSectionGap

    function refresh() {
        var out = [];
        if (root.device) {
            // qmllint disable missing-property
            var nets = root.device.networks.values;
            // qmllint enable missing-property
            for (var i = 0; i < nets.length; i++) {
                var n = nets[i];
                out.push({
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
        var next = Model.sortNetworks(out);
        if (Model.rowsNeedRebuild(root.rows, next, root.joining))
            root.rows = next;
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

    onDeviceChanged: refresh()
    onActiveChanged: if (!active) {
        root.joining = "";
        root.menuFor = "";
        details.open = false;
        hidden.open = false;
    }
    Component.onCompleted: refresh()

    Binding {
        target: root.device
        property: "scannerEnabled"
        value: root.active
        when: root.device !== null
    }

    Connections {
        target: root.device ? root.device.networks : null
        function onValuesChanged() {
            root.refresh();
        }
    }

    Instantiator {
        model: root.device ? root.device.networks : null
        delegate: QtObject {
            id: watcher
            required property var modelData
            readonly property bool c: modelData.connected
            readonly property bool k: modelData.known
            readonly property real s: modelData.signalStrength
            readonly property int st: modelData.state
            onCChanged: {
                if (c && root.joining === modelData.name)
                    root.joining = "";
                root.refresh();
            }
            onKChanged: root.refresh()
            onSChanged: root.refresh()
            onStChanged: root.refresh()
            property Connections failures: Connections {
                target: watcher.modelData
                function onConnectionFailed(reason) {
                    root.failedName = watcher.modelData.name;
                }
            }
        }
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

    // Details sheet (also "Network Settings…").
    property var sheetHost: null
    SettingsSheet {
        id: details
        parent: root.sheetHost
        property var net: null
        property string ip: "—"
        property string router: "—"
        property var autojoin: null
        title: details.net ? details.net.name : ""
        onDismissed: open = false

        function show(r) {
            details.net = r;
            details.ip = "—";
            details.router = "—";
            details.autojoin = null;
            details.open = true;
            if (r && r.connected && root.device) {
                detailsProc.command = St.detailsArgs(root.device.name);
                detailsProc.running = true;
            }
            if (r) {
                autoRead.command = St.autoconnectReadArgs(r.name);
                autoRead.running = true;
            }
        }

        Process {
            id: detailsProc
            stdout: StdioCollector {
                id: detailsOut
                onStreamFinished: {
                    var d = St.parseDeviceShow(detailsOut.text);
                    details.ip = d.ip;
                    details.router = d.router;
                }
            }
        }
        Process {
            id: autoRead
            stdout: StdioCollector {
                id: autoOut
                onStreamFinished: details.autojoin = St.parseAutoconnect(autoOut.text)
            }
        }
        Process {
            id: autoSet
        }

        SettingsGroup {
            SettingsRow {
                first: true
                title: "Automatically join this network"
                MacSwitch {
                    enabled: details.autojoin !== null
                    opacity: enabled ? 1 : 0.4
                    checked: details.autojoin === true
                    onToggled: {
                        details.autojoin = !details.autojoin;
                        autoSet.command = St.autoconnectSetArgs(details.net.name, details.autojoin);
                        autoSet.running = true;
                    }
                }
            }
            SettingsRow {
                visible: details.net !== null && details.net.connected
                height: visible ? Tokens.setRowHeight : 0
                title: "IP address"
                Text {
                    text: details.ip
                    color: Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.setFontSize
                }
            }
            SettingsRow {
                visible: details.net !== null && details.net.connected
                height: visible ? Tokens.setRowHeight : 0
                title: "Router"
                Text {
                    text: details.router
                    color: Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.setFontSize
                }
            }
        }

        Item {
            width: parent.width
            height: Tokens.setButtonHeight
            SettingsButton {
                text: "Forget This Network…"
                destructive: true
                onClicked: {
                    details.open = false;
                    forget.ask(details.net);
                }
            }
            SettingsButton {
                anchors.right: parent.right
                text: "Done"
                prominent: true
                onClicked: details.open = false
            }
        }
    }

    // Forget confirmation.
    SettingsSheet {
        id: forget
        parent: root.sheetHost
        property var net: null
        title: forget.net ? "Forget Wi-Fi network “" + forget.net.name + "”?" : ""
        onDismissed: open = false

        function ask(r) {
            forget.net = r;
            forget.open = true;
        }

        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: "This computer will no longer join this network automatically."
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
                text: "Forget"
                prominent: true
                onClicked: {
                    if (forget.net)
                        forget.net.net.forget();
                    forget.open = false;
                }
            }
        }
    }

    // "Other…": join a hidden network. The password goes to nmcli on stdin.
    SettingsSheet {
        id: hidden
        parent: root.sheetHost
        title: "Find and join a Wi-Fi network."
        property string error: ""
        onDismissed: close()

        function show() {
            hidden.error = "";
            ssid.text = "";
            pass.text = "";
            hidden.open = true;
            ssid.focusField();
        }
        function close() {
            pass.text = "";
            hidden.open = false;
        }

        Process {
            id: hiddenProc
            stdinEnabled: true
            property string secret: ""
            onStarted: {
                write(hiddenProc.secret + "\n");
                hiddenProc.secret = "";
            }
            onExited: (code, status) => {
                if (code === 0)
                    hidden.close();
                else
                    hidden.error = "Couldn't join “" + ssid.text + "”.";
            }
        }

        SettingsField {
            id: ssid
            placeholder: "Network Name"
        }
        SettingsField {
            id: pass
            placeholder: "Password (leave empty for an open network)"
            secret: true
            onAccepted: joinHidden.clicked()
        }
        Text {
            visible: hidden.error !== ""
            width: parent.width
            text: hidden.error
            color: Tokens.errorColor
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setCaptionSize
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            SettingsButton {
                text: "Cancel"
                onClicked: hidden.close()
            }
            SettingsButton {
                id: joinHidden
                text: "Join"
                prominent: true
                enabled: ssid.text.trim().length > 0 && !hiddenProc.running
                onClicked: {
                    var args = St.hiddenJoinArgs(ssid.text);
                    if (args.length === 0)
                        return;
                    hidden.error = "";
                    hiddenProc.secret = pass.text;
                    pass.text = "";
                    hiddenProc.command = args;
                    hiddenProc.running = true;
                }
            }
        }
    }
}
