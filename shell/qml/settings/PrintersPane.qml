pragma ComponentBehavior: Bound
import QtQuick
import ".."
import "../lib/printers.js" as P

// System Settings > Printers: the CUPS queues (network printers found by
// cups-browsed show up by themselves), with a details sheet per printer
// (default, pause, test page, jobs, remove) and an Add Printer sheet that
// lists devices lpinfo finds and sets them up driverless (IPP Everywhere).
// State and commands live in services/Printers.qml, which polls while this
// pane is shown.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    // services/Printers.qml (shell.qml passes it in through SettingsWindow).
    property var printers: null
    readonly property var queues: root.printers ? root.printers.printers : []
    readonly property bool busy: root.printers ? root.printers.busy : false

    spacing: Tokens.setSectionGap

    component Value: Text {
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }

    component Note: Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }

    Text {
        visible: root.printers !== null && root.printers.error !== ""
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: root.printers ? root.printers.error : ""
        color: Tokens.errorColor
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }

    SettingsGroup {
        visible: root.queues.length > 0
        Repeater {
            model: root.queues
            delegate: SettingsRow {
                id: row
                required property var modelData
                required property int index
                readonly property bool isDefault: root.printers !== null && root.printers.defaultName === row.modelData.name
                first: row.index === 0
                height: Tokens.setRowHeight + 8
                title: row.modelData.name
                subtitle: P.stateLabel(row.modelData, row.isDefault)
                leading: SettingsTile {
                    glyph: "printer"
                    tint: "#8e8e93"
                }
                onClicked: details.show(row.modelData.name)
                SettingsButton {
                    text: "Details…"
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: details.show(row.modelData.name)
                }
            }
        }
    }

    SettingsGroup {
        visible: root.queues.length === 0
        SettingsRow {
            first: true
            title: "No printers"
        }
    }

    SettingsButton {
        text: "Add Printer…"
        onClicked: add.show()
    }

    Note {
        text: "Printers on your network appear here by themselves. USB printers and ones that do not announce themselves can be added with Add Printer. Other options are in CUPS at http://localhost:631."
    }

    // Details sheet.
    SettingsSheet {
        id: details
        parent: root.sheetHost
        property string name: ""
        readonly property var queue: root.printers ? root.printers.printerNamed(details.name) : null
        readonly property var jobs: root.printers ? root.printers.jobsOf(details.name) : []
        readonly property bool isDefault: root.printers !== null && root.printers.defaultName === details.name
        title: details.name
        onDismissed: open = false

        function show(name) {
            details.name = name;
            details.open = true;
        }
        // Removed (here or elsewhere): nothing left to show.
        onQueueChanged: if (details.open && details.queue === null) details.open = false

        SettingsGroup {
            SettingsRow {
                first: true
                title: "Status"
                Value {
                    text: details.queue ? P.stateLabel(details.queue, false) : "—"
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            SettingsRow {
                title: "Connection"
                Value {
                    text: details.queue ? P.connection(details.queue.device) : "—"
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            SettingsRow {
                title: "Default printer"
                Value {
                    text: details.isDefault ? "Yes" : "No"
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        SettingsGroup {
            visible: details.jobs.length > 0
            title: "Print Jobs"
            Repeater {
                model: details.jobs
                delegate: SettingsRow {
                    id: job
                    required property var modelData
                    required property int index
                    first: job.index === 0
                    title: job.modelData.id
                    subtitle: job.modelData.user
                    SettingsButton {
                        text: "Cancel"
                        enabled: !root.busy
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: root.printers.cancelJob(job.modelData.id)
                    }
                }
            }
        }

        Flow {
            width: parent.width
            spacing: 8
            SettingsButton {
                text: "Set as Default"
                visible: !details.isDefault
                enabled: !root.busy
                onClicked: root.printers.makeDefault(details.name)
            }
            SettingsButton {
                text: details.queue && details.queue.state === "paused" ? "Resume" : "Pause"
                enabled: !root.busy
                onClicked: root.printers.setEnabled(details.name, details.queue ? details.queue.state === "paused" : false)
            }
            SettingsButton {
                text: "Print Test Page"
                enabled: !root.busy
                onClicked: root.printers.testPage(details.name)
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            SettingsButton {
                text: "Remove Printer…"
                destructive: true
                onClicked: remove.ask(details.name)
            }
            SettingsButton {
                text: "Done"
                prominent: true
                onClicked: details.open = false
            }
        }
    }

    // Remove confirmation.
    SettingsSheet {
        id: remove
        parent: root.sheetHost
        property string name: ""
        title: "Remove “" + remove.name + "”?"
        onDismissed: open = false

        function ask(name) {
            remove.name = name;
            remove.open = true;
        }

        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: "Its waiting print jobs are cancelled. A network printer that announces itself comes back by itself."
            color: Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setFontSize
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            SettingsButton {
                text: "Cancel"
                onClicked: remove.open = false
            }
            SettingsButton {
                text: "Remove"
                prominent: true
                enabled: !root.busy
                onClicked: {
                    root.printers.remove(remove.name);
                    remove.open = false;
                }
            }
        }
    }

    // Add Printer: devices lpinfo finds that are not queues yet.
    SettingsSheet {
        id: add
        parent: root.sheetHost
        title: "Add Printer"
        onDismissed: open = false

        function show() {
            add.open = true;
            if (root.printers)
                root.printers.rescan();
        }

        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: !root.printers ? ""
                : root.printers.scanning ? "Looking for printers…"
                : root.printers.found.length > 0 ? "Printers found:"
                : root.printers.scanned ? "No new printers found. Check that the printer is on and plugged in or on this network."
                : ""
            color: Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setFontSize
        }
        SettingsGroup {
            visible: root.printers !== null && root.printers.found.length > 0
            Repeater {
                model: root.printers ? root.printers.found : []
                delegate: SettingsRow {
                    id: dev
                    required property var modelData
                    required property int index
                    first: dev.index === 0
                    title: dev.modelData.title
                    subtitle: dev.modelData.kind
                    leading: SettingsTile {
                        glyph: "printer"
                        tint: "#8e8e93"
                    }
                    SettingsButton {
                        text: "Add"
                        prominent: true
                        enabled: !root.busy
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: root.printers.add(dev.modelData.name, dev.modelData.uri)
                    }
                }
            }
        }
        Text {
            visible: root.printers !== null && root.printers.error !== ""
            width: parent.width
            wrapMode: Text.Wrap
            text: root.printers ? root.printers.error : ""
            color: Tokens.errorColor
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setFontSize
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            SettingsButton {
                text: "Scan Again"
                enabled: root.printers !== null && !root.printers.scanning
                onClicked: root.printers.rescan()
            }
            SettingsButton {
                text: "Done"
                prominent: true
                onClicked: add.open = false
            }
        }
    }
}
