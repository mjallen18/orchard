pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../controlcentre"
import ".."
import "../lib/datetime.js" as D
import "../lib/format.js" as Format

// System Settings > Date & Time: automatic time (NTP) and the time zone,
// which timedatectl changes (polkit asks for approval through the session's
// authentication agent), and the menu-bar clock's look (preferences keys
// clock.*). The system's state is read while the pane shows.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var prefs: null

    // timedatectl show: {zone, canNtp, ntp, synced}.
    property var state: ({ zone: "", canNtp: false, ntp: false, synced: false })
    property bool loaded: false
    property string error: ""
    property var zones: []

    readonly property var clockOpts: D.clockOptions(root.prefs ? root.prefs.values : null)

    spacing: Tokens.setSectionGap

    function isLocked(key) {
        return root.prefs !== null && root.prefs.isLocked(key);
    }
    function value(key) {
        return root.prefs ? root.prefs.values[key] : null;
    }
    function toggle(key, fallback) {
        var v = root.value(key);
        root.prefs.set(key, !(v === null || v === undefined ? fallback : v));
    }

    function refresh() {
        if (!show.running)
            show.running = true;
    }
    function run(argv) {
        if (argv.length === 0 || change.running)
            return;
        root.error = "";
        change.command = argv;
        change.running = true;
    }

    Component.onCompleted: refresh()
    onActiveChanged: if (!active) zone.open = false

    Process {
        id: show
        command: D.showArgs()
        stdout: StdioCollector {
            id: showOut
            onStreamFinished: {
                root.state = D.parseShow(showOut.text);
                root.loaded = true;
            }
        }
    }
    Process {
        id: zoneList
        command: D.zonesArgs()
        stdout: StdioCollector {
            id: zoneOut
            onStreamFinished: root.zones = D.parseZones(zoneOut.text)
        }
    }
    // One change at a time; the state is read again after it.
    Process {
        id: change
        stderr: StdioCollector {
            id: changeErr
        }
        onExited: (code, exitStatus) => {
            if (code !== 0)
                root.error = D.failure(changeErr.text);
            else
                zone.open = false;
            root.refresh();
        }
    }
    Timer {
        interval: 5000
        repeat: true
        running: root.active
        onTriggered: root.refresh()
    }

    component Value: Text {
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }
    component Caption: Text {
        width: parent ? parent.width : 0
        wrapMode: Text.Wrap
        leftPadding: 4
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }

    SettingsGroup {
        SettingsRow {
            first: true
            title: "Set time and date automatically"
            subtitle: !root.loaded ? "" : !root.state.canNtp ? "No time service is available"
                : root.state.ntp ? (root.state.synced ? "Synchronised" : "Synchronising…") : "Off"
            MacSwitch {
                enabled: root.loaded && root.state.canNtp && !change.running
                checked: root.state.ntp
                onToggled: root.run(D.setNtpArgs(!root.state.ntp))
            }
        }
        SettingsRow {
            title: "Time zone"
            subtitle: root.state.zone !== "" ? D.zoneTitle(root.state.zone) : ""
            SettingsButton {
                text: "Change…"
                enabled: root.loaded && !change.running
                anchors.verticalCenter: parent.verticalCenter
                onClicked: zone.show()
            }
        }
    }

    Text {
        visible: root.error !== ""
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: root.error
        color: Tokens.errorColor
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }

    SettingsGroup {
        title: "Menu Bar Clock"
        SettingsRow {
            first: true
            title: "Preview"
            Value {
                text: Format.clockString(new Date(), root.clockOpts)
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        SettingsRow {
            title: "24-hour time"
            locked: root.isLocked("clock.hour24")
            MacSwitch {
                enabled: root.prefs !== null
                checked: root.clockOpts.hour24
                onToggled: root.toggle("clock.hour24", false)
            }
        }
        SettingsRow {
            title: "Show the day of the week"
            locked: root.isLocked("clock.showWeekday")
            MacSwitch {
                enabled: root.prefs !== null
                checked: root.clockOpts.weekday
                onToggled: root.toggle("clock.showWeekday", true)
            }
        }
        SettingsRow {
            title: "Show the date"
            locked: root.isLocked("clock.showDate")
            MacSwitch {
                enabled: root.prefs !== null
                checked: root.clockOpts.date
                onToggled: root.toggle("clock.showDate", true)
            }
        }
        SettingsRow {
            title: "Show seconds"
            locked: root.isLocked("clock.showSeconds")
            MacSwitch {
                enabled: root.prefs !== null
                checked: root.clockOpts.seconds
                onToggled: root.toggle("clock.showSeconds", false)
            }
        }
    }

    Caption {
        text: "Changing the time zone or automatic time asks for an administrator's approval. On a system whose configuration sets time.timeZone, the time zone can't be changed here."
    }

    // Time zone chooser: a search over timedatectl's list.
    SettingsSheet {
        id: zone
        parent: root.sheetHost
        title: "Time Zone"
        onDismissed: open = false

        readonly property var matches: D.filterZones(root.zones, search.text, 8)

        function show() {
            search.text = "";
            zone.open = true;
            if (root.zones.length === 0 && !zoneList.running)
                zoneList.running = true;
            search.focusField();
        }

        SettingsField {
            id: search
            placeholder: "Search for a city or region"
        }
        SettingsGroup {
            visible: zone.matches.length > 0
            Repeater {
                model: zone.matches
                delegate: SettingsRow {
                    id: zr
                    required property string modelData
                    required property int index
                    first: zr.index === 0
                    title: D.zoneTitle(zr.modelData)
                    subtitle: zr.modelData === root.state.zone ? "Current" : ""
                    SettingsButton {
                        text: "Set"
                        enabled: !change.running && zr.modelData !== root.state.zone
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: root.run(D.setZoneArgs(zr.modelData))
                    }
                }
            }
        }
        Text {
            visible: zone.matches.length === 0
            width: parent.width
            wrapMode: Text.Wrap
            text: root.zones.length === 0 ? "Reading time zones…" : "No time zone matches."
            color: Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setFontSize
        }
        Text {
            visible: root.error !== ""
            width: parent.width
            wrapMode: Text.Wrap
            text: root.error
            color: Tokens.errorColor
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setCaptionSize
        }
        Row {
            anchors.right: parent.right
            SettingsButton {
                text: "Done"
                prominent: true
                onClicked: zone.open = false
            }
        }
    }
}
