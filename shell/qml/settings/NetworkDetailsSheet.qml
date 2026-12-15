pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../controlcentre"
import ".."
import "../lib/network.js" as N

// The Details… sheet of System Settings > Network: macOS's sheet with its
// own sidebar. General (the service's addresses, auto-connect), TCP/IP (DHCP
// or a manual address), DNS servers and search domains, and Hardware (MAC
// address, MTU). Written with `nmcli connection modify` and applied with
// `nmcli device reapply`; secrets are never read. NetworkPane.qml owns it.
SettingsSheet {
    id: details

    component Value: Text {
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
        elide: Text.ElideMiddle
        horizontalAlignment: Text.AlignRight
    }
    component Caption: Text {
        width: parent ? parent.width : 0
        wrapMode: Text.Wrap
        leftPadding: 4
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }

    cardWidth: Tokens.setDetailsSheetWidth
    title: details.row ? details.row.label : ""
    onDismissed: open = false

    // The service rows and saved connections (the pane's, kept current by it).
    property var rows: []
    property var conns: []
    // A change was written: the pane reads the services again.
    signal applied
    // Forget Connection… was pressed: the pane asks for confirmation.
    signal forgetRequested(string uuid, string name)

    property var row: null
    property string rowId: ""
    // The saved connection being edited ("" = read-only details).
    property string conUuid: ""
    property var before: null
    property var form: null
    property string section: "general"
    property string error: ""
    readonly property bool editable: details.conUuid !== "" && details.form !== null
    readonly property var sections: N.sections(details.row, details.conUuid !== "")
    readonly property var dev: details.row ? details.row.dev : null
    readonly property var live: N.detailRows(details.dev)
    readonly property bool addrEditable: details.form !== null
        && (details.form.ipv4Mode === "manual" || details.form.ipv4Mode === "dhcp-manual")

    function show(r) {
        details.row = r;
        details.rowId = r.id;
        details.conUuid = N.editableUuid(r, details.conns);
        details.before = null;
        details.form = null;
        details.section = "general";
        details.error = "";
        details.open = true;
        if (details.conUuid !== "") {
            reader.command = N.settingsArgs(details.conUuid);
            reader.running = true;
        }
    }
    // The list refreshed: take the same service's new live values.
    function follow() {
        var r = details.rows.filter(x => x.id === details.rowId)[0];
        if (r)
            details.row = r;
    }
    function setF(key, value) {
        var f = Object.assign({}, details.form);
        f[key] = value;
        details.form = f;
        details.error = "";
    }
    function addTo(key, value) {
        var v = String(value || "").trim();
        if (v === "" || details.form[key].indexOf(v) >= 0)
            return;
        details.setF(key, details.form[key].concat([v]));
    }
    function removeFrom(key, value) {
        details.setF(key, details.form[key].filter(x => x !== value));
    }
    function save() {
        if (!details.editable) {
            details.open = false;
            return;
        }
        var bad = N.validate(details.form);
        if (bad) {
            details.error = bad.message;
            details.section = bad.field === "dns" || bad.field === "search" ? "dns"
                : bad.field === "mtu" || bad.field === "mac" ? "hardware" : "tcpip";
            return;
        }
        var args = N.modifyArgs(details.before, details.form);
        if (args.length === 0) {
            details.open = false;
            return;
        }
        writer.command = args;
        writer.running = true;
    }

    Process {
        id: reader
        stdout: StdioCollector {
            id: readerOut
            onStreamFinished: {
                var f = N.formFrom(N.parseSettings(readerOut.text));
                details.before = f;
                details.form = Object.assign({}, f);
            }
        }
    }
    Process {
        id: writer
        stderr: StdioCollector {
            id: writerErr
        }
        onExited: (code, exitStatus) => {
            if (code !== 0) {
                details.error = writerErr.text.trim().split("\n")[0] || "NetworkManager refused the change.";
                return;
            }
            // Apply now to a connection that is up; otherwise it applies
            // the next time it connects.
            const re = details.row && details.row.connected ? N.reapplyArgs(details.row.device) : [];
            if (re.length > 0)
                Quickshell.execDetached(re);
            details.open = false;
            details.applied();
        }
    }

    Row {
        width: parent.width
        spacing: 16

        // The sheet's own sidebar.
        Column {
            width: Tokens.setDetailsSidebarWidth
            spacing: 2
            Repeater {
                model: details.sections
                delegate: Rectangle {
                    id: sec
                    required property var modelData
                    width: parent.width
                    height: 26
                    radius: 6
                    color: details.section === sec.modelData.id ? Tokens.accent
                        : secArea.containsMouse ? Tokens.setGroupFill : "transparent"
                    Text {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: sec.modelData.label
                        color: details.section === sec.modelData.id ? Tokens.textOnAccent : Tokens.textPrimary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.setFontSize
                    }
                    MouseArea {
                        id: secArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: details.section = sec.modelData.id
                    }
                }
            }
        }

        Column {
            id: pageCol
            width: parent.width - Tokens.setDetailsSidebarWidth - 16
            spacing: 12

            Caption {
                visible: details.conUuid !== "" && details.form === null
                text: "Reading settings…"
            }

            // General: live addresses, and auto-connect.
            SettingsGroup {
                visible: details.section === "general"
                Repeater {
                    model: details.live
                    delegate: SettingsRow {
                        id: dr
                        required property var modelData
                        required property int index
                        first: dr.index === 0
                        title: dr.modelData.label
                        Value {
                            width: Math.min(implicitWidth, pageCol.width * 0.6)
                            text: dr.modelData.value
                        }
                    }
                }
                SettingsRow {
                    visible: details.editable
                    height: visible ? Tokens.setRowHeight : 0
                    first: details.live.length === 0
                    title: details.row && details.row.kind === "wifi" ? "Automatically join this network" : "Connect automatically"
                    MacSwitch {
                        checked: details.form !== null && details.form.autoconnect
                        onToggled: details.setF("autoconnect", !details.form.autoconnect)
                    }
                }
            }
            Caption {
                visible: details.section === "general" && details.conUuid === ""
                text: "This device has no saved connection to change."
            }

            // TCP/IP.
            SettingsGroup {
                visible: details.section === "tcpip" && details.form !== null
                SettingsRow {
                    first: true
                    title: "Configure IPv4"
                    SettingsPopUp {
                        model: details.form ? N.modesWith(N.IPV4_MODES, details.form.ipv4Mode) : []
                        value: details.form ? details.form.ipv4Mode : ""
                        onPicked: v => details.setF("ipv4Mode", v)
                    }
                }
                SettingsRow {
                    title: "IP address"
                    SettingsField {
                        visible: details.addrEditable
                        width: 180
                        text: details.form ? details.form.ip : ""
                        placeholder: "192.168.1.20"
                        onTextChanged: if (details.form && text !== details.form.ip) details.setF("ip", text)
                    }
                    Value {
                        visible: !details.addrEditable
                        text: details.live.length > 0 ? details.live[0].value : "—"
                    }
                }
                SettingsRow {
                    title: "Subnet mask"
                    SettingsField {
                        visible: details.addrEditable
                        width: 180
                        text: details.form ? details.form.mask : ""
                        placeholder: "255.255.255.0"
                        onTextChanged: if (details.form && text !== details.form.mask) details.setF("mask", text)
                    }
                    Value {
                        visible: !details.addrEditable
                        text: details.live.length > 1 ? details.live[1].value : "—"
                    }
                }
                SettingsRow {
                    title: "Router"
                    SettingsField {
                        visible: details.form !== null && details.form.ipv4Mode === "manual"
                        width: 180
                        text: details.form ? details.form.router : ""
                        placeholder: "Optional"
                        onTextChanged: if (details.form && text !== details.form.router) details.setF("router", text)
                    }
                    Value {
                        visible: details.form === null || details.form.ipv4Mode !== "manual"
                        text: details.dev && details.dev.gateway ? details.dev.gateway : "—"
                    }
                }
                SettingsRow {
                    title: "Configure IPv6"
                    SettingsPopUp {
                        model: details.form ? N.modesWith(N.IPV6_MODES, details.form.ipv6Mode) : []
                        value: details.form ? details.form.ipv6Mode : ""
                        onPicked: v => details.setF("ipv6Mode", v)
                    }
                }
            }
            Caption {
                visible: details.section === "tcpip" && details.form !== null && details.form.ipv4Mode === "dhcp-manual"
                text: "DHCP still sets the router and DNS; this address is used as well."
            }

            // DNS: servers and search domains set here, on top of DHCP's.
            SettingsGroup {
                visible: details.section === "dns" && details.form !== null
                title: "DNS Servers"
                Repeater {
                    model: details.form ? details.form.dns : []
                    delegate: SettingsRow {
                        id: dnsRow
                        required property string modelData
                        required property int index
                        first: dnsRow.index === 0
                        title: dnsRow.modelData
                        SettingsButton {
                            text: "−"
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: details.removeFrom("dns", dnsRow.modelData)
                        }
                    }
                }
                // What DHCP gives, while nothing is set here.
                Repeater {
                    model: details.form && details.form.dns.length === 0 && details.dev ? details.dev.dns : []
                    delegate: SettingsRow {
                        id: autoDns
                        required property string modelData
                        required property int index
                        first: autoDns.index === 0
                        title: autoDns.modelData
                        subtitle: "From DHCP"
                    }
                }
                SettingsRow {
                    first: details.form !== null && details.form.dns.length === 0 && (!details.dev || details.dev.dns.length === 0)
                    SettingsField {
                        id: dnsField
                        width: 220
                        placeholder: "Add a server, such as 1.1.1.1"
                        onAccepted: {
                            details.addTo("dns", dnsField.text);
                            dnsField.text = "";
                        }
                    }
                    SettingsButton {
                        text: "+"
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: {
                            details.addTo("dns", dnsField.text);
                            dnsField.text = "";
                        }
                    }
                }
            }
            SettingsGroup {
                visible: details.section === "dns" && details.form !== null
                title: "Search Domains"
                Repeater {
                    model: details.form ? details.form.search : []
                    delegate: SettingsRow {
                        id: searchRow
                        required property string modelData
                        required property int index
                        first: searchRow.index === 0
                        title: searchRow.modelData
                        SettingsButton {
                            text: "−"
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: details.removeFrom("search", searchRow.modelData)
                        }
                    }
                }
                SettingsRow {
                    first: details.form !== null && details.form.search.length === 0
                    SettingsField {
                        id: searchField
                        width: 220
                        placeholder: "Add a domain, such as lan"
                        onAccepted: {
                            details.addTo("search", searchField.text);
                            searchField.text = "";
                        }
                    }
                    SettingsButton {
                        text: "+"
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: {
                            details.addTo("search", searchField.text);
                            searchField.text = "";
                        }
                    }
                }
            }

            // Hardware.
            SettingsGroup {
                visible: details.section === "hardware" && details.form !== null
                SettingsRow {
                    first: true
                    title: "MAC address"
                    Value {
                        text: details.dev && details.dev.hwaddr ? details.dev.hwaddr : "—"
                    }
                }
                SettingsRow {
                    title: "Address to use"
                    SettingsPopUp {
                        model: details.form ? N.modesWith(N.MAC_MODES, details.form.mac, details.form.mac) : []
                        value: details.form ? details.form.mac : ""
                        onPicked: v => details.setF("mac", v)
                    }
                }
                SettingsRow {
                    title: "MTU"
                    SettingsField {
                        width: 120
                        text: details.form ? details.form.mtu : ""
                        placeholder: "Automatic"
                        onTextChanged: if (details.form && text !== details.form.mtu) details.setF("mtu", text)
                    }
                }
            }
        }
    }

    Text {
        visible: details.error !== ""
        width: parent.width
        wrapMode: Text.Wrap
        text: details.error
        color: Tokens.errorColor
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }

    Item {
        width: parent.width
        height: Tokens.setButtonHeight
        SettingsButton {
            visible: details.conUuid !== ""
            text: "Forget Connection…"
            destructive: true
            onClicked: details.forgetRequested(details.conUuid, details.row ? details.row.label : "")
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            SettingsButton {
                visible: details.editable
                text: "Cancel"
                onClicked: details.open = false
            }
            SettingsButton {
                text: details.editable ? "OK" : "Done"
                prominent: true
                enabled: !writer.running
                onClicked: details.save()
            }
        }
    }
}
