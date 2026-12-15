pragma ComponentBehavior: Bound
import QtQuick
import ".."
import "../lib/prefs.js" as P

// System Settings > Keyboard: key repeat rate and the delay until repeat,
// as Preferences keys (applied to Hyprland by services/CompositorSettings).
// Layouts come from NixOS's services.xserver.xkb.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var prefs: null

    readonly property var rate: P.SCHEMA["keyboard.repeatRate"]
    readonly property var delay: P.SCHEMA["keyboard.repeatDelay"]

    function isLocked(key) {
        return root.prefs !== null && root.prefs.isLocked(key);
    }

    function value(key) {
        return root.prefs ? root.prefs.values[key] : P.SCHEMA[key].default;
    }

    spacing: Tokens.setSectionGap

    // A fixed width, so the sliders of different rows start at the same
    // place whatever their end labels ("Slow", "Short"...) are.
    component Caption: Text {
        width: Tokens.setSliderCaptionWidth
        horizontalAlignment: Text.AlignHCenter
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }

    SettingsGroup {
        title: "Keyboard"

        SettingsRow {
            first: true
            height: Tokens.setRowHeight + 8
            title: "Key repeat rate"
            locked: root.isLocked("keyboard.repeatRate")
            Caption {
                text: "Slow"
            }
            SettingsSlider {
                width: 200
                anchors.verticalCenter: parent.verticalCenter
                value: (root.value("keyboard.repeatRate") - root.rate.min) / (root.rate.max - root.rate.min)
                onCommitted: v => root.prefs.set("keyboard.repeatRate", root.rate.min + v * (root.rate.max - root.rate.min))
            }
            Caption {
                text: "Fast"
            }
        }
        SettingsRow {
            height: Tokens.setRowHeight + 8
            title: "Delay until repeat"
            locked: root.isLocked("keyboard.repeatDelay")
            Caption {
                text: "Long"
            }
            // Left is long, as on macOS.
            SettingsSlider {
                width: 200
                anchors.verticalCenter: parent.verticalCenter
                value: (root.delay.max - root.value("keyboard.repeatDelay")) / (root.delay.max - root.delay.min)
                onCommitted: v => root.prefs.set("keyboard.repeatDelay", root.delay.max - v * (root.delay.max - root.delay.min))
            }
            Caption {
                text: "Short"
            }
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: "Keyboard layouts (input sources) aren't changed here: they are part of the system configuration, so ask whoever set up this computer. On NixOS they are services.xserver.xkb."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
}
