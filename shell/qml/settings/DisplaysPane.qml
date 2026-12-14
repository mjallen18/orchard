pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../bar"
import "../controlcentre"
import "../services"
import ".."
import "../lib/settings.js" as St
import "../lib/prefs.js" as P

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
    property var prefs: null
    readonly property bool hasSensor: root.autoBrightness !== null && root.autoBrightness.available

    // Run the light sensor while the pane shows, so the switch can appear.
    Binding {
        target: root.autoBrightness
        property: "watching"
        value: root.active
        when: root.autoBrightness !== null
    }

    spacing: Tokens.setSectionGap

    // Night Shift (services/ServiceSettings -> hyprsunset): its colour
    // temperature and its schedule, as Preferences keys.
    function value(key) {
        return root.prefs ? root.prefs.values[key] : P.SCHEMA[key].default;
    }
    function locked(key) {
        return root.prefs !== null && root.prefs.isLocked(key);
    }
    readonly property var temp: P.SCHEMA["nightShift.temperature"]
    readonly property var timeModel: {
        var out = [];
        for (var m = 0; m < 24 * 60; m += 30) {
            var t = String(Math.floor(m / 60)).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0");
            out.push({ value: t, label: t });
        }
        return out;
    }
    function withValue(model, v) {
        return model.some(m => m.value === v) ? model : [{ value: v, label: v }].concat(model);
    }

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
            locked: root.locked("keyboard.autoBacklight")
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
            locked: root.locked("display.autoBrightness")
            subtitle: root.hasSensor && root.autoBrightness.lux >= 0
                ? "Ambient light: " + Math.round(root.autoBrightness.lux) + " lux" : "Reading the light sensor\u2026"
            MacSwitch {
                checked: root.autoBrightness !== null && root.autoBrightness.engaged
                onToggled: root.autoBrightness.desktopState.setAutoBrightness(!root.autoBrightness.engaged)
            }
        }
    }

    SettingsGroup {
        visible: root.prefs !== null
        title: "Night Shift"
        SettingsRow {
            first: true
            locked: root.locked("nightShift.schedule")
            title: "Schedule"
            MacSwitch {
                checked: root.value("nightShift.schedule")
                onToggled: root.prefs.set("nightShift.schedule", !root.value("nightShift.schedule"))
            }
        }
        SettingsRow {
            visible: root.value("nightShift.schedule")
            locked: root.locked("nightShift.from") || root.locked("nightShift.to")
            title: "From"
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.withValue(root.timeModel, root.value("nightShift.from"))
                value: root.value("nightShift.from")
                onPicked: v => root.prefs.set("nightShift.from", v)
            }
            Text {
                text: "To"
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setCaptionSize
                anchors.verticalCenter: parent.verticalCenter
            }
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.withValue(root.timeModel, root.value("nightShift.to"))
                value: root.value("nightShift.to")
                onPicked: v => root.prefs.set("nightShift.to", v)
            }
        }
        SettingsRow {
            height: Tokens.setRowHeight + 8
            locked: root.locked("nightShift.temperature")
            title: "Temperature"
            Text {
                text: "More warm"
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setCaptionSize
                anchors.verticalCenter: parent.verticalCenter
            }
            // Left is warmest, as on macOS.
            SettingsSlider {
                width: 200
                anchors.verticalCenter: parent.verticalCenter
                value: (root.temp.max - root.value("nightShift.temperature")) / (root.temp.max - root.temp.min)
                onCommitted: v => root.prefs.set("nightShift.temperature", root.temp.max - v * (root.temp.max - root.temp.min))
            }
            Text {
                text: "Less warm"
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setCaptionSize
                anchors.verticalCenter: parent.verticalCenter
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
