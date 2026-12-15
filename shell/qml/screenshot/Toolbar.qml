pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import ".."
import "../controlcentre"
import "../lib/screenshot.js" as S

// macOS's Cmd+Shift+5 toolbar: pick what to capture (the screen, a window, a
// selection) or record (the screen or a selection), set the timer, where to
// save and the pointer under Options, then Capture or Record. The options are
// preferences keys screenshot.* (services/Screenshot.qml). Escape closes it;
// it fades before the picture is taken (the service waits a moment).
PanelWindow {
    id: root

    // services/Screenshot.qml
    property var service: null
    readonly property bool open: root.service !== null && root.service.toolbarOpen
    property bool optionsOpen: false

    onOpenChanged: if (open) {
        root.optionsOpen = false;
        // On the monitor the user is working on.
        var name = "";
        // qmllint disable missing-property
        if (Hyprland.focusedMonitor)
            name = Hyprland.focusedMonitor.name;
        // qmllint enable missing-property
        var screens = Quickshell.screens;
        for (var i = 0; i < screens.length; i++) {
            if (screens[i].name === name) {
                root.screen = screens[i];
                break;
            }
        }
    }

    component Pill: Rectangle {
        id: pill
        property string text: ""
        property bool selected: false
        property bool prominent: false
        property bool dimmed: false
        signal clicked

        implicitWidth: label.implicitWidth + 22
        implicitHeight: 30
        radius: height / 2
        color: pill.prominent || pill.selected ? Tokens.accent
            : area.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
        opacity: pill.dimmed ? 0.4 : 1

        Text {
            id: label
            anchors.centerIn: parent
            text: pill.text
            color: pill.prominent || pill.selected ? Tokens.textOnAccent : Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: 13
            font.weight: pill.prominent ? Font.DemiBold : Font.Normal
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onClicked: pill.clicked()
        }
    }

    component OptionRow: Row {
        property string title: ""
        spacing: 8
        Text {
            width: 90
            anchors.verticalCenter: parent.verticalCenter
            text: parent.title
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
    }

    visible: root.open
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-screenshot"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors.bottom: true
    // qmllint disable missing-property
    margins.bottom: 110
    // qmllint enable missing-property
    implicitWidth: column.implicitWidth + 24
    implicitHeight: column.implicitHeight + 24

    FocusScope {
        anchors.fill: parent
        focus: root.open
        Keys.onEscapePressed: root.service.toolbarOpen = false
        Keys.onReturnPressed: root.service.start()
        Keys.onEnterPressed: root.service.start()

        Column {
            id: column
            anchors.centerIn: parent
            spacing: 10

            // Options: timer, where to save, pointer.
            GlassModule {
                visible: root.optionsOpen
                anchors.horizontalCenter: parent.horizontalCenter
                radius: 18
                width: options.implicitWidth + 28
                height: options.implicitHeight + 24

                Column {
                    id: options
                    x: 14
                    y: 12
                    spacing: 8

                    OptionRow {
                        title: "Timer"
                        Repeater {
                            model: S.DELAYS
                            delegate: Pill {
                                id: dl
                                required property var modelData
                                text: dl.modelData.label
                                selected: root.service && root.service.options.delay === dl.modelData.value
                                onClicked: root.service.setOption("screenshot.delay", dl.modelData.value)
                            }
                        }
                    }
                    OptionRow {
                        title: "Save to"
                        Repeater {
                            model: S.LOCATIONS
                            delegate: Pill {
                                id: loc
                                required property var modelData
                                text: loc.modelData.label
                                selected: root.service && root.service.options.to === loc.modelData.value
                                onClicked: root.service.setOption("screenshot.location", loc.modelData.value)
                            }
                        }
                    }
                    OptionRow {
                        title: "Pointer"
                        Pill {
                            text: root.service && root.service.options.pointer ? "Show Pointer" : "Hide Pointer"
                            selected: root.service !== null && root.service.options.pointer
                            dimmed: root.service !== null && !S.pointerApplies(root.service.mode)
                            onClicked: root.service.setOption("screenshot.pointer", !root.service.options.pointer)
                        }
                    }
                }
            }

            GlassModule {
                anchors.horizontalCenter: parent.horizontalCenter
                radius: height / 2
                width: bar.implicitWidth + 24
                height: bar.implicitHeight + 16

                Row {
                    id: bar
                    x: 12
                    y: 8
                    spacing: 4

                    Repeater {
                        model: S.MODES
                        delegate: Row {
                            id: modeItem
                            required property var modelData
                            spacing: 4
                            // A divider before the recording group.
                            Rectangle {
                                visible: modeItem.modelData.id === "record-screen"
                                width: 1
                                height: 22
                                anchors.verticalCenter: parent.verticalCenter
                                color: Tokens.ccRim
                            }
                            Pill {
                                text: modeItem.modelData.label
                                selected: root.service !== null && root.service.mode === modeItem.modelData.id
                                onClicked: root.service.mode = modeItem.modelData.id
                            }
                        }
                    }
                    Rectangle {
                        width: 1
                        height: 22
                        anchors.verticalCenter: parent.verticalCenter
                        color: Tokens.ccRim
                    }
                    Pill {
                        text: "Options"
                        selected: root.optionsOpen
                        onClicked: root.optionsOpen = !root.optionsOpen
                    }
                    Pill {
                        text: root.service ? S.actionLabel(root.service.mode) : "Capture"
                        prominent: true
                        onClicked: root.service.start()
                    }
                    Pill {
                        text: "✕"
                        onClicked: root.service.toolbarOpen = false
                    }
                }
            }
        }
    }
}
