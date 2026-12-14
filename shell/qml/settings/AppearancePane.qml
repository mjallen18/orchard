pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../lib/prefs.js" as P
import "../lib/appearance.js" as A

// System Settings > Appearance (programs.orchard.appearance): light, dark or
// Auto and the accent for the shell and apps; the pointer, fonts and title
// bar buttons for apps. Preferences keys, applied by services/ThemeSettings.
// The app rows are disabled when appearance.enable is false (no
// $ORCHARD_THEME).
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var prefs: null

    readonly property bool available: (Quickshell.env("ORCHARD_THEME") ?? "") !== ""
    readonly property var cursorSize: P.SCHEMA["appearance.cursor.size"]
    readonly property var textSize: P.SCHEMA["appearance.fonts.size"]

    // Installed families, plus the chosen one if it isn't (yet).
    function fontModel(key) {
        var fams = Qt.fontFamilies();
        var cur = root.value(key);
        if (fams.indexOf(cur) < 0)
            fams = [cur].concat(fams);
        return fams.map(f => ({ value: f, label: f }));
    }

    // Auto's times, every half hour.
    readonly property var timeModel: {
        var out = [];
        for (var m = 0; m < 24 * 60; m += 30) {
            var t = String(Math.floor(m / 60)).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0");
            out.push({ value: t, label: t });
        }
        return out;
    }

    // The chosen time, listed even when it isn't on the half hour.
    function withValue(model, v) {
        return model.some(m => m.value === v) ? model : [{ value: v, label: v }].concat(model);
    }

    readonly property var sizeModel: {
        var out = [];
        for (var i = root.textSize.min; i <= root.textSize.max; i++)
            out.push({ value: String(i), label: i + " pt" });
        return out;
    }

    function isLocked(key) {
        return root.prefs !== null && root.prefs.isLocked(key);
    }

    function value(key) {
        return root.prefs ? root.prefs.values[key] : P.SCHEMA[key].default;
    }

    spacing: Tokens.setSectionGap
    enabled: root.prefs !== null

    component Caption: Text {
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }

    // A thumbnail of a window in that mode; the chosen one is outlined.
    component ModeTile: Column {
        id: tile
        property string mode: ""
        property string label: ""
        readonly property bool chosen: root.value("appearance.mode") === tile.mode
        readonly property bool dark: tile.mode === "dark"
        spacing: 5

        Rectangle {
            width: 68
            height: 46
            radius: 7
            color: tile.dark ? "#3a3a3c" : "#d1d1d6"
            border.width: tile.chosen ? 2 : 0
            border.color: Tokens.accent
            clip: true

            // Auto: the right half is the dark thumbnail.
            Rectangle {
                visible: tile.mode === "auto"
                x: parent.width / 2
                width: parent.width / 2
                height: parent.height
                color: "#3a3a3c"
                z: 1
                Rectangle {
                    x: 8 - parent.x
                    y: 8
                    width: 52
                    height: 32
                    radius: 4
                    color: "#1c1c1e"
                }
            }

            Rectangle {
                x: 8
                y: 8
                width: 52
                height: 32
                radius: 4
                color: tile.dark ? "#1c1c1e" : "#ffffff"
                Row {
                    x: 4
                    y: 4
                    spacing: 2
                    Repeater {
                        model: ["#ff5f57", "#febc2e", "#28c840"]
                        delegate: Rectangle {
                            required property string modelData
                            width: 4
                            height: 4
                            radius: 2
                            color: modelData
                        }
                    }
                }
                Rectangle {
                    x: 4
                    y: 13
                    width: 30
                    height: 3
                    radius: 1.5
                    color: tile.dark ? "#48484a" : "#e5e5ea"
                }
                Rectangle {
                    x: 4
                    y: 19
                    width: 22
                    height: 3
                    radius: 1.5
                    color: tile.dark ? "#48484a" : "#e5e5ea"
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.prefs.set("appearance.mode", tile.mode)
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tile.label
            color: tile.chosen ? Tokens.textPrimary : Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setCaptionSize
            font.weight: tile.chosen ? Font.DemiBold : Font.Normal
        }
    }

    SettingsGroup {
        SettingsRow {
            first: true
            height: 96
            title: "Appearance"
            locked: root.isLocked("appearance.mode")
            ModeTile {
                anchors.verticalCenter: parent.verticalCenter
                mode: "light"
                label: "Light"
            }
            ModeTile {
                anchors.verticalCenter: parent.verticalCenter
                mode: "dark"
                label: "Dark"
            }
            ModeTile {
                anchors.verticalCenter: parent.verticalCenter
                mode: "auto"
                label: "Auto"
            }
        }
        SettingsRow {
            visible: root.value("appearance.mode") === "auto"
            title: "Light from"
            locked: root.isLocked("appearance.auto.light") || root.isLocked("appearance.auto.dark")
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.withValue(root.timeModel, root.value("appearance.auto.light"))
                value: root.value("appearance.auto.light")
                onPicked: v => root.prefs.set("appearance.auto.light", v)
            }
            Caption {
                text: "Dark from"
            }
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.withValue(root.timeModel, root.value("appearance.auto.dark"))
                value: root.value("appearance.auto.dark")
                onPicked: v => root.prefs.set("appearance.auto.dark", v)
            }
        }
        SettingsRow {
            title: "Accent colour"
            locked: root.isLocked("appearance.accent")
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Repeater {
                    model: A.ACCENT_NAMES
                    delegate: Rectangle {
                        id: dot
                        required property string modelData
                        readonly property bool chosen: root.value("appearance.accent") === dot.modelData
                        width: 18
                        height: 18
                        radius: 9
                        color: A.accent(dot.modelData, Tokens.dark)
                        border.width: 1
                        border.color: Qt.rgba(0, 0, 0, 0.15)
                        // The chosen one has a white centre, as on macOS.
                        Rectangle {
                            visible: dot.chosen
                            anchors.centerIn: parent
                            width: 6
                            height: 6
                            radius: 3
                            color: "white"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.prefs.set("appearance.accent", dot.modelData)
                        }
                    }
                }
            }
        }
    }

    SettingsGroup {
        title: "Pointer"
        enabled: root.available
        opacity: enabled ? 1 : 0.4

        SettingsRow {
            first: true
            title: "Pointer colour"
            locked: root.isLocked("appearance.cursor.style")
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: [{ value: "black", label: "Black" }, { value: "white", label: "White" }]
                value: root.value("appearance.cursor.style")
                onPicked: v => root.prefs.set("appearance.cursor.style", v)
            }
        }
        SettingsRow {
            height: Tokens.setRowHeight + 8
            title: "Pointer size"
            locked: root.isLocked("appearance.cursor.size")
            Caption {
                text: "Normal"
            }
            SettingsSlider {
                width: 200
                anchors.verticalCenter: parent.verticalCenter
                value: (root.value("appearance.cursor.size") - root.cursorSize.min)
                       / (root.cursorSize.max - root.cursorSize.min)
                onCommitted: v => root.prefs.set("appearance.cursor.size",
                                                 root.cursorSize.min + v * (root.cursorSize.max - root.cursorSize.min))
            }
            Caption {
                text: "Large"
            }
        }
    }

    SettingsGroup {
        title: "Fonts"
        enabled: root.available
        opacity: enabled ? 1 : 0.4

        SettingsRow {
            first: true
            title: "System font"
            locked: root.isLocked("appearance.fonts.sans")
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.fontModel("appearance.fonts.sans")
                value: root.value("appearance.fonts.sans")
                onPicked: v => root.prefs.set("appearance.fonts.sans", v)
            }
        }
        SettingsRow {
            title: "Monospace font"
            locked: root.isLocked("appearance.fonts.monospace")
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.fontModel("appearance.fonts.monospace")
                value: root.value("appearance.fonts.monospace")
                onPicked: v => root.prefs.set("appearance.fonts.monospace", v)
            }
        }
        SettingsRow {
            title: "Text size"
            locked: root.isLocked("appearance.fonts.size")
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.sizeModel
                value: String(root.value("appearance.fonts.size"))
                onPicked: v => root.prefs.set("appearance.fonts.size", Number(v))
            }
        }
    }

    SettingsGroup {
        title: "Windows"
        enabled: root.available
        opacity: enabled ? 1 : 0.4

        SettingsRow {
            first: true
            title: "Title bar buttons"
            locked: root.isLocked("appearance.buttons")
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: [{ value: "left", label: "Left" }, { value: "right", label: "Right" }]
                value: root.value("appearance.buttons")
                onPicked: v => root.prefs.set("appearance.buttons", v)
            }
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: root.available
            ? "Applies to the shell, GTK and Qt apps, Ghostty and the pointer; Qt apps change when they next open. The menu bar's colour follows the wallpaper."
            : "Applies to the shell. Apps are left alone: programs.orchard.appearance.enable is false."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
}
