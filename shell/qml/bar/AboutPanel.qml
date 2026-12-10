pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."
import "../lib/about.js" as About

// About This Computer: every value is read from the system with FileView and
// shows "—" when the file is missing or empty.
PanelWindow {
    id: root

    property bool open: false

    visible: open
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    implicitWidth: Tokens.aboutWidth
    implicitHeight: content.implicitHeight + Tokens.sheetPadding * 2

    FileView {
        id: hostFile
        path: "/proc/sys/kernel/hostname"
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: modelFile
        path: "/proc/device-tree/model"
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: osFile
        path: "/etc/os-release"
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: memFile
        path: "/proc/meminfo"
        blockLoading: true
        printErrors: false
    }

    // FileView.text() throws while the file is unreadable; treat as missing.
    function read(view) {
        try {
            return view.text();
        } catch (e) {
            return "";
        }
    }

    readonly property var fields: root.open ? [
        { label: "Name", value: About.orDash(read(hostFile)) },
        { label: "Model", value: About.cleanModel(read(modelFile)) },
        { label: "NixOS", value: About.osVersion(read(osFile)) },
        { label: "Memory", value: About.memTotal(read(memFile)) }
    ] : []

    Rectangle {
        anchors.fill: parent
        radius: Tokens.panelRadius
        color: Tokens.menuTint
        border.width: 1
        border.color: Tokens.ccRim

        FocusScope {
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.open = false

            Column {
                id: content
                x: Tokens.sheetPadding
                y: Tokens.sheetPadding
                width: parent.width - Tokens.sheetPadding * 2
                spacing: Tokens.aboutRowSpacing

                Text {
                    text: "About This Computer"
                    color: Tokens.textPrimary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.aboutTitleSize
                    font.weight: Font.Bold
                }

                Repeater {
                    model: root.fields

                    delegate: Row {
                        id: fieldRow
                        required property var modelData
                        width: content.width
                        spacing: Tokens.sheetSpacing

                        Text {
                            width: Tokens.aboutLabelWidth
                            text: fieldRow.modelData.label
                            color: Tokens.textSecondary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.panelFontSize
                        }
                        Text {
                            width: parent.width - Tokens.aboutLabelWidth - Tokens.sheetSpacing
                            text: fieldRow.modelData.value
                            wrapMode: Text.Wrap
                            color: Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.panelFontSize
                        }
                    }
                }

                Rectangle {
                    width: Tokens.buttonMinWidth
                    height: Tokens.buttonHeight
                    radius: Tokens.buttonRadius
                    color: Tokens.buttonFill
                    anchors.right: parent.right

                    Text {
                        anchors.centerIn: parent
                        text: "Close"
                        color: Tokens.textPrimary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.panelFontSize
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.open = false
                    }
                }
            }
        }
    }
}
