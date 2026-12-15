pragma ComponentBehavior: Bound
import QtQuick
import "../controlcentre"
import ".."
import "../lib/prefs.js" as P

// System Settings > Trackpad: tracking speed, tap to click and natural
// scrolling, plus a mouse's scrolling direction. Preferences keys, applied
// to Hyprland by services/CompositorSettings; tracking speed is Hyprland's
// one pointer sensitivity, so it also sets a mouse's.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var prefs: null

    readonly property var speed: P.SCHEMA["pointer.speed"]

    function isLocked(key) {
        return root.prefs !== null && root.prefs.isLocked(key);
    }

    function value(key) {
        return root.prefs ? root.prefs.values[key] : P.SCHEMA[key].default;
    }

    function toggle(key) {
        root.prefs.set(key, !root.value(key));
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
        title: "Point & Click"

        SettingsRow {
            first: true
            height: Tokens.setRowHeight + 8
            title: "Tracking speed"
            locked: root.isLocked("pointer.speed")
            Caption {
                text: "Slow"
            }
            SettingsSlider {
                width: 200
                anchors.verticalCenter: parent.verticalCenter
                value: (root.value("pointer.speed") - root.speed.min) / (root.speed.max - root.speed.min)
                onCommitted: v => root.prefs.set("pointer.speed", root.speed.min + v * (root.speed.max - root.speed.min))
            }
            Caption {
                text: "Fast"
            }
        }
        SettingsRow {
            title: "Tap to click"
            locked: root.isLocked("trackpad.tapToClick")
            MacSwitch {
                enabled: root.prefs !== null
                checked: root.value("trackpad.tapToClick")
                onToggled: root.toggle("trackpad.tapToClick")
            }
        }
    }

    SettingsGroup {
        title: "Scroll"

        SettingsRow {
            first: true
            title: "Natural scrolling"
            locked: root.isLocked("trackpad.naturalScroll")
            subtitle: "Content tracks finger movement"
            height: Tokens.setRowHeight + 12
            MacSwitch {
                enabled: root.prefs !== null
                checked: root.value("trackpad.naturalScroll")
                onToggled: root.toggle("trackpad.naturalScroll")
            }
        }
        SettingsRow {
            title: "Natural scrolling for mice"
            locked: root.isLocked("mouse.naturalScroll")
            MacSwitch {
                enabled: root.prefs !== null
                checked: root.value("mouse.naturalScroll")
                onToggled: root.toggle("mouse.naturalScroll")
            }
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: "Tracking speed applies to mice too."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
}
