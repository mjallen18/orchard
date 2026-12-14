pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../lib/prefs.js" as P

// System Settings > Appearance: the app look of programs.orchard.appearance
// (light or dark WhiteSur, the pointer, fonts, the title bar buttons), as
// Preferences keys applied by services/ThemeSettings. The shell itself stays
// dark. Disabled when appearance.enable is false (no $ORCHARD_THEME).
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

    readonly property var sizeModel: {
        var out = [];
        for (var i = root.textSize.min; i <= root.textSize.max; i++)
            out.push({ value: String(i), label: i + " pt" });
        return out;
    }

    function value(key) {
        return root.prefs ? root.prefs.values[key] : P.SCHEMA[key].default;
    }

    spacing: Tokens.setSectionGap
    enabled: root.available && root.prefs !== null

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
        opacity: root.enabled ? 1 : 0.4

        Rectangle {
            width: 68
            height: 46
            radius: 7
            color: tile.dark ? "#3a3a3c" : "#d1d1d6"
            border.width: tile.chosen ? 2 : 0
            border.color: Tokens.accent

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
        }
    }

    SettingsGroup {
        title: "Pointer"

        SettingsRow {
            first: true
            title: "Pointer colour"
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

        SettingsRow {
            first: true
            title: "System font"
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.fontModel("appearance.fonts.sans")
                value: root.value("appearance.fonts.sans")
                onPicked: v => root.prefs.set("appearance.fonts.sans", v)
            }
        }
        SettingsRow {
            title: "Monospace font"
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.fontModel("appearance.fonts.monospace")
                value: root.value("appearance.fonts.monospace")
                onPicked: v => root.prefs.set("appearance.fonts.monospace", v)
            }
        }
        SettingsRow {
            title: "Text size"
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

        SettingsRow {
            first: true
            title: "Title bar buttons"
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
            ? "Applies to GTK and Qt apps, Ghostty and the pointer; Qt apps change when they next open. The menu bar, Dock and the rest of the shell stay dark."
            : "Off: programs.orchard.appearance.enable is false, so Orchard leaves the app look alone."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
}
