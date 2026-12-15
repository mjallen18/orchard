pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Pipewire
import ".."
import "../lib/ccmodel.js" as Model

// Sound output list (macOS 27's Sound module expanded): every hardware sink,
// the default one ticked; a click makes that output the default.
Column {
    id: root

    signal settingsRequested

    // Hardware outputs only: no application streams, nothing without audio.
    // qmllint disable missing-property
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio !== null)
    // qmllint enable missing-property
    readonly property var rows: Model.outputRows(
        root.sinks.map(n => ({ id: n.id, name: n.name, description: n.description, nickname: n.nickname })),
        Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.id : null)

    function choose(id) {
        var n = root.sinks.find(s => s.id === id);
        if (n)
            Pipewire.preferredDefaultAudioSink = n;
    }

    width: parent ? parent.width : 0

    PickerHeader {
        title: "Sound"
        hasSwitch: false
    }

    PickerSection {
        height: 24
        text: "Output"
    }

    Text {
        visible: root.rows.length === 0
        width: parent.width
        height: visible ? Tokens.ccRowHeight : 0
        verticalAlignment: Text.AlignVCenter
        leftPadding: Tokens.menuItemPaddingX
        text: "No output devices"
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.panelFontSize
    }

    // Many outputs scroll after about seven rows.
    Flickable {
        width: parent.width
        height: Math.min(outList.implicitHeight, (Tokens.ccRowHeight + 4) * 7.5)
        contentHeight: outList.implicitHeight
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: outList
            width: parent.width

            Repeater {
                model: root.rows

                delegate: PickerRow {
                    required property var modelData
                    text: modelData.label
                    iconName: modelData.icon
                    checked: modelData.checked
                    onClicked: root.choose(modelData.id)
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
        text: "Sound Settings…"
        onClicked: root.settingsRequested()
    }
}
