pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Pipewire
import "../bar"
import "../controlcentre"
import ".."
import "../lib/settings.js" as St

// System Settings > Sound: output volume and mute, the output devices,
// input volume with a live level meter, and the input devices. A device
// click makes it the default, as the macOS table does.
Column {
    id: root

    property bool active: false
    property var sheetHost: null

    // qmllint disable missing-property
    readonly property var nodes: Pipewire.nodes.values.filter(n => !n.isStream && n.audio !== null)
    readonly property var sinks: root.nodes.filter(n => n.isSink)
    readonly property var sources: root.nodes.filter(n => !n.isSink)
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    // qmllint enable missing-property

    function plain(list) {
        return list.map(n => ({ id: n.id, name: n.name, description: n.description, nickname: n.nickname }));
    }

    spacing: Tokens.setSectionGap

    PwObjectTracker {
        objects: [root.sink, root.source].filter(n => n !== null)
    }

    component VolumeRow: SettingsRow {
        id: vr
        required property var node
        property string lowGlyph: "speaker-0"
        property string highGlyph: "speaker-3"
        readonly property bool ready: vr.node !== null && vr.node.audio !== null
        height: Tokens.setRowHeight + 4

        Glyph {
            name: vr.lowGlyph
            implicitSize: 14
            color: Tokens.textSecondary
            anchors.verticalCenter: parent.verticalCenter
        }
        SettingsSlider {
            width: 220
            enabled: vr.ready
            opacity: enabled ? 1 : 0.4
            anchors.verticalCenter: parent.verticalCenter
            value: vr.ready ? St.sliderVolume(vr.node.audio.volume, vr.node.audio.muted) : 0
            onMoved: v => {
                vr.node.audio.volume = v;
                if (v > 0 && vr.node.audio.muted)
                    vr.node.audio.muted = false;
            }
        }
        Glyph {
            name: vr.highGlyph
            implicitSize: 16
            color: Tokens.textSecondary
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    component DeviceTable: SettingsGroup {
        id: table
        required property var devices
        required property var nodes
        property bool input: false
        Repeater {
            model: table.devices
            delegate: Rectangle {
                id: dev
                required property var modelData
                required property int index
                width: parent ? parent.width : 0
                height: Tokens.setRowHeight - 6
                color: dev.modelData.selected ? Tokens.accent : "transparent"
                radius: dev.modelData.selected ? 6 : 0

                Text {
                    x: Tokens.setRowPadX
                    width: parent.width * 0.6
                    anchors.verticalCenter: parent.verticalCenter
                    text: dev.modelData.label
                    elide: Text.ElideRight
                    color: dev.modelData.selected ? Tokens.textOnAccent : Tokens.textPrimary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.setFontSize
                }
                Text {
                    x: parent.width * 0.68
                    anchors.verticalCenter: parent.verticalCenter
                    text: dev.modelData.type
                    color: dev.modelData.selected ? Tokens.textOnAccent : Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.setFontSize
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        var n = table.nodes.find(x => x.id === dev.modelData.id);
                        if (!n)
                            return;
                        if (table.input)
                            Pipewire.preferredDefaultAudioSource = n;
                        else
                            Pipewire.preferredDefaultAudioSink = n;
                    }
                }
            }
        }
        SettingsRow {
            visible: table.devices.length === 0
            height: visible ? Tokens.setRowHeight : 0
            first: true
            title: table.input ? "No input devices" : "No output devices"
        }
    }

    SettingsGroup {
        VolumeRow {
            first: true
            title: "Output volume"
            node: root.sink
        }
        SettingsRow {
            title: "Mute"
            MacSwitch {
                enabled: root.sink !== null && root.sink.audio !== null
                checked: enabled && root.sink.audio.muted
                onToggled: root.sink.audio.muted = !root.sink.audio.muted
            }
        }
    }

    DeviceTable {
        title: "Output"
        nodes: root.sinks
        devices: St.deviceRows(root.plain(root.sinks), root.sink ? root.sink.id : null, "output")
    }

    SettingsGroup {
        VolumeRow {
            first: true
            title: "Input volume"
            node: root.source
            lowGlyph: "speaker-1"
            highGlyph: "speaker-3"
        }
        SettingsRow {
            title: "Input level"
            Row {
                id: meter
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                readonly property real level: peaks.peak
                Repeater {
                    model: 15
                    delegate: Rectangle {
                        required property int index
                        width: 10
                        height: 10
                        radius: 2
                        color: (index + 0.5) / 15 <= meter.level ? Tokens.setConnectedDot : Tokens.trackFill
                    }
                }
            }
        }
    }

    PwNodePeakMonitor {
        id: peaks
        node: root.source
        enabled: root.active && root.source !== null
    }

    DeviceTable {
        title: "Input"
        input: true
        nodes: root.sources
        devices: St.deviceRows(root.plain(root.sources), root.source ? root.source.id : null, "input")
    }
}
