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
    implicitHeight: content.implicitHeight + Tokens.aboutPaddingY * 2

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

    // About This Mac: the model name large, its parenthesised detail under
    // it ("MacBook Pro" / "16-inch, M2 Pro, 2023"); the host name stands in
    // when there is no device-tree model.
    readonly property var model: About.splitModel(root.open ? read(modelFile) : "")
    readonly property string hostName: About.orDash(root.open ? read(hostFile) : "")

    readonly property var fields: root.open ? [
        { label: "Name", value: root.hostName },
        { label: "Memory", value: About.memTotal(read(memFile)) },
        { label: "NixOS", value: About.osVersion(read(osFile)) }
    ] : []

    Rectangle {
        anchors.fill: parent
        radius: Tokens.sheetRadius
        color: Tokens.menuTint
        border.width: 1
        border.color: Tokens.ccRim

        FocusScope {
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.open = false

            Column {
                id: content
                y: Tokens.aboutPaddingY
                width: parent.width

                Text {
                    x: Tokens.sheetPadding
                    width: parent.width - Tokens.sheetPadding * 2
                    text: root.model.name !== "—" ? root.model.name : root.hostName
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: Tokens.textPrimary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.aboutTitleSize
                    font.weight: Font.Bold
                }

                Text {
                    x: Tokens.sheetPadding
                    width: parent.width - Tokens.sheetPadding * 2
                    visible: root.model.detail !== ""
                    text: root.model.detail
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.aboutDetailSize
                }

                Item {
                    width: 1
                    height: Tokens.aboutDetailGap
                }

                Repeater {
                    model: root.fields

                    // Label right-aligned against the column split, value in
                    // grey after it, as About This Mac lays out its rows.
                    delegate: Item {
                        id: fieldRow
                        required property var modelData
                        width: content.width
                        height: Math.max(Tokens.aboutRowHeight, valueText.implicitHeight)

                        Text {
                            x: Tokens.sheetPadding
                            width: Tokens.aboutLabelRight - Tokens.sheetPadding
                            text: fieldRow.modelData.label
                            horizontalAlignment: Text.AlignRight
                            color: Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.aboutFontSize
                        }
                        Text {
                            id: valueText
                            x: Tokens.aboutLabelRight + Tokens.aboutColumnGap
                            width: parent.width - x - Tokens.sheetPadding
                            text: fieldRow.modelData.value
                            wrapMode: Text.Wrap
                            color: Tokens.textSecondary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.aboutFontSize
                        }
                    }
                }

                Item {
                    width: 1
                    height: Tokens.aboutButtonGap
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(Tokens.buttonMinWidth, closeLabel.implicitWidth + Tokens.buttonPaddingX * 2)
                    height: Tokens.buttonHeight
                    radius: Tokens.buttonRadius
                    color: Tokens.sheetButtonFill

                    Text {
                        id: closeLabel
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
