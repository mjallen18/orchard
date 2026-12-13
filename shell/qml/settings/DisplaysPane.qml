pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../bar"
import "../controlcentre"
import "../services"
import ".."
import "../lib/settings.js" as St

// System Settings > Displays: each connected display (resolution, the size
// it looks like at its scale, refresh rate), display brightness and the
// keyboard backlight, and automatic brightness and the keyboard backlight in
// low light when there is an ambient light sensor (services/AutoBrightness,
// services/KeyboardBacklight). Resolution and scale come from the Hyprland
// configuration (programs.orchard monitors), so they are shown, not set.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var displays: []
    property var autoBrightness: null
    readonly property bool hasSensor: root.autoBrightness !== null && root.autoBrightness.available

    // Run the light sensor while the pane shows, so the switch can appear.
    Binding {
        target: root.autoBrightness
        property: "watching"
        value: root.active
        when: root.autoBrightness !== null
    }

    spacing: Tokens.setSectionGap

    function start() {
        if (root.active)
            monitors.running = true;
    }
    onActiveChanged: start()
    Component.onCompleted: start()

    Process {
        id: monitors
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            id: monitorsOut
            onStreamFinished: root.displays = St.displayRows(monitorsOut.text)
        }
    }

    Brightness {
        id: display
        minPercent: 1
        exponent: Tokens.displayExponent
        active: root.active
    }
    Brightness {
        id: keyboard
        device: Tokens.keyboardBacklight
        active: root.active
    }

    // One group per display.
    Repeater {
        model: root.displays
        delegate: SettingsGroup {
            id: disp
            required property var modelData
            title: disp.modelData.label

            SettingsRow {
                first: true
                title: "Resolution"
                Text {
                    text: disp.modelData.looksLike
                    color: Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.setFontSize
                }
            }
            SettingsRow {
                title: "Pixels"
                Text {
                    text: disp.modelData.resolution + " at " + disp.modelData.scale + "×"
                    color: Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.setFontSize
                }
            }
            SettingsRow {
                title: "Refresh rate"
                Text {
                    text: disp.modelData.refresh
                    color: Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.setFontSize
                }
            }
        }
    }

    SettingsGroup {
        visible: display.available || keyboard.available
        title: "Brightness"

        SettingsRow {
            visible: display.available
            height: visible ? Tokens.setRowHeight + 4 : 0
            first: true
            title: "Display"
            Glyph {
                name: "sun"
                implicitSize: 12
                color: Tokens.textSecondary
                anchors.verticalCenter: parent.verticalCenter
            }
            SettingsSlider {
                width: 220
                anchors.verticalCenter: parent.verticalCenter
                value: display.value
                onMoved: v => display.set(v)
                onCommitted: display.flush()
            }
            Glyph {
                name: "sun"
                implicitSize: 16
                color: Tokens.textSecondary
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        SettingsRow {
            visible: keyboard.available
            height: visible ? Tokens.setRowHeight + 4 : 0
            first: !display.available
            title: "Keyboard"
            Glyph {
                name: "keyboard-brightness"
                implicitSize: 12
                color: Tokens.textSecondary
                anchors.verticalCenter: parent.verticalCenter
            }
            SettingsSlider {
                width: 220
                anchors.verticalCenter: parent.verticalCenter
                value: keyboard.value
                onMoved: v => keyboard.set(v)
                onCommitted: keyboard.flush()
            }
            Glyph {
                name: "keyboard-brightness"
                implicitSize: 16
                color: Tokens.textSecondary
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        // macOS's Keyboard setting; here beside the keyboard slider.
        SettingsRow {
            visible: root.hasSensor && keyboard.available
            height: visible ? Tokens.setRowHeight + 8 : 0
            title: "Adjust keyboard brightness in low light"
            subtitle: "Lights the keys in the dark and turns them off in bright light"
            MacSwitch {
                checked: root.autoBrightness !== null && root.autoBrightness.keyboardEngaged
                onToggled: root.autoBrightness.desktopState.setAutoKeyboard(!root.autoBrightness.keyboardEngaged)
            }
        }
        SettingsRow {
            visible: root.hasSensor && display.available
            height: visible ? Tokens.setRowHeight + 8 : 0
            title: "Automatically adjust brightness"
            subtitle: root.hasSensor && root.autoBrightness.lux >= 0
                ? "Ambient light: " + Math.round(root.autoBrightness.lux) + " lux" : "Reading the light sensor\u2026"
            MacSwitch {
                checked: root.autoBrightness !== null && root.autoBrightness.engaged
                onToggled: root.autoBrightness.desktopState.setAutoBrightness(!root.autoBrightness.engaged)
            }
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: "Resolution and scaling are set by programs.orchard.monitors in your NixOS configuration."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
}
