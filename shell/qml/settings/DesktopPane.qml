pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import "../controlcentre"
import ".."
import "../lib/dock.js" as D
import "../lib/hotcorners.js" as H
import "../lib/wallpaper.js" as W

// System Settings > Desktop & Dock: the wallpaper (picture of the day, the
// one from the Nix configuration, or a picture from ~/Pictures/Wallpapers)
// and the Dock's size, magnification and auto-hide. Choices are
// Preferences overrides and win over the Nix defaults.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var dockState: null
    property var desktopState: null
    property var prefs: null

    // The settings behind these controls (programs.orchard.lockedSettings).
    function isLocked(key) {
        var prefs = root.dockState ? root.dockState.prefs : root.desktopState ? root.desktopState.prefs : null;
        return prefs !== null && prefs.isLocked(key);
    }

    readonly property string home: Quickshell.env("HOME")
    readonly property string configured: Quickshell.env("ORCHARD_WALLPAPER") ?? ""
    readonly property string choice: root.desktopState ? root.desktopState.wallpaper : ""
    readonly property var shown: W.effective(root.choice, root.configured)

    function choose(w) {
        if (root.desktopState)
            root.desktopState.setWallpaper(w);
    }

    spacing: Tokens.setSectionGap

    component Thumb: Item {
        id: thumb
        property string source: ""
        property string label: ""
        property bool selected: false
        signal picked
        width: 120
        height: 68 + 20

        Rectangle {
            id: frame
            width: parent.width
            height: 68
            radius: 8
            color: Tokens.subtleFill
            border.width: thumb.selected ? 3 : 0
            border.color: Tokens.accent

            Image {
                anchors.fill: parent
                anchors.margins: thumb.selected ? 4 : 0
                source: thumb.source
                sourceSize.width: 240
                sourceSize.height: 136
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                clip: true
            }
            MouseArea {
                anchors.fill: parent
                onClicked: thumb.picked()
            }
        }
        Text {
            y: frame.height + 4
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: thumb.label
            elide: Text.ElideMiddle
            color: Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setCaptionSize
        }
    }

    component Folder: Repeater {
        id: folderRep
        required property string dir
        model: FolderListModel {
            folder: "file://" + folderRep.dir
            nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.JPG", "*.JPEG", "*.PNG"]
            showDirs: false
            showHidden: false
        }
        delegate: Thumb {
            required property string filePath
            required property string fileName
            // A folder that does not exist makes FolderListModel list the
            // working directory instead: only show files that live in it.
            visible: root.active && filePath.indexOf(folderRep.dir + "/") === 0 && W.isImage(fileName) && filePath !== root.configured
            width: visible ? 120 : 0
            source: visible ? "file://" + filePath : ""
            label: fileName.replace(/\.[^.]+$/, "")
            selected: !root.shown.bing && root.shown.path === filePath
            onPicked: root.choose(filePath)
        }
    }

    SettingsGroup {
        title: "Wallpaper"
        // A locked wallpaper can't be chosen: the thumbnails and the
        // Use Configuration button go dead and say why.
        enabled: !root.isLocked("wallpaper")
        opacity: enabled ? 1 : 0.5

        Flow {
            width: parent.width
            padding: 14
            spacing: 14

            Thumb {
                source: root.active ? "file://" + root.home + "/.local/state/orchard/wallpaper.jpg" : ""
                label: "Picture of the Day"
                selected: root.shown.bing
                onPicked: root.choose(W.BING)
            }
            Thumb {
                visible: root.configured !== ""
                source: visible && root.active ? "file://" + root.configured : ""
                label: "From Configuration"
                selected: !root.shown.bing && root.shown.path === root.configured
                onPicked: root.choose(root.configured)
            }
            Folder {
                dir: root.home + "/Pictures/Wallpapers"
            }
        }

        Text {
            width: parent.width
            leftPadding: 14
            bottomPadding: 12
            wrapMode: Text.Wrap
            text: root.isLocked("wallpaper") ? "Set by your administrator" : "Add pictures to ~/Pictures/Wallpapers to choose them here."
            color: Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setCaptionSize
        }

        SettingsRow {
            visible: root.desktopState !== null && root.desktopState.wallpaperChosen
            height: visible ? Tokens.setRowHeight : 0
            title: "Chosen here; overrides programs.orchard.wallpaper"
            SettingsButton {
                text: "Use Configuration"
                onClicked: root.desktopState.resetWallpaper()
            }
        }
    }

    SettingsGroup {
        title: "Dock"

        SettingsRow {
            first: true
            height: Tokens.setRowHeight + 8
            title: "Size"
            locked: root.isLocked("dock.iconSize")
            Text {
                text: "Small"
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setCaptionSize
                anchors.verticalCenter: parent.verticalCenter
            }
            SettingsSlider {
                width: 200
                anchors.verticalCenter: parent.verticalCenter
                readonly property real span: D.ICON_SIZE_MAX - D.ICON_SIZE_MIN
                value: root.dockState ? (root.dockState.iconSize - D.ICON_SIZE_MIN) / span : 0.5
                onMoved: v => root.dockState.setIconSize(D.ICON_SIZE_MIN + v * span, false)
                onCommitted: v => root.dockState.setIconSize(D.ICON_SIZE_MIN + v * span, true)
            }
            Text {
                text: "Large"
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setCaptionSize
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        SettingsRow {
            title: "Magnification"
            locked: root.isLocked("dock.magnify")
            MacSwitch {
                enabled: root.dockState !== null
                checked: root.dockState ? root.dockState.magnify : false
                onToggled: root.dockState.setMagnify(!root.dockState.magnify)
            }
        }
        SettingsRow {
            title: "Automatically hide and show the Dock"
            locked: root.isLocked("dock.autohide")
            MacSwitch {
                enabled: root.dockState !== null
                checked: root.dockState ? root.dockState.autohide : false
                onToggled: root.dockState.setAutohide(!root.dockState.autohide)
            }
        }
    }

    SettingsGroup {
        title: "Hot Corners"
        Repeater {
            model: H.CORNERS
            delegate: SettingsRow {
                id: cornerRow
                required property var modelData
                required property int index
                first: cornerRow.index === 0
                title: cornerRow.modelData.label
                locked: root.prefs !== null && root.prefs.isLocked(cornerRow.modelData.key)
                SettingsPopUp {
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: root.prefs !== null
                    model: H.ACTIONS.map(a => ({ value: a.value, label: a.label }))
                    value: root.prefs ? String(root.prefs.values[cornerRow.modelData.key] ?? "none") : "none"
                    onPicked: v => root.prefs.set(cornerRow.modelData.key, v)
                }
            }
        }
    }
}
