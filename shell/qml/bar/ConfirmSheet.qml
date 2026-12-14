pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Cancel / action confirmation, centred on the screen. Layer-shell with the
// `orchard-menu` namespace so it is blurred; takes keyboard focus for Escape.
PanelWindow {
    id: root

    property bool open: false
    property string title: ""
    property string button: ""
    signal confirmed
    signal cancelled

    function cancel() {
        open = false;
        cancelled();
    }

    function confirm() {
        open = false;
        confirmed();
    }

    visible: open
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // No anchors: the compositor centres an unanchored layer surface.
    implicitWidth: Tokens.sheetWidth
    implicitHeight: content.implicitHeight + Tokens.sheetPaddingTop + Tokens.sheetPadding

    Rectangle {
        anchors.fill: parent
        radius: Tokens.sheetRadius
        color: Tokens.menuTint
        border.width: 1
        border.color: Tokens.ccRim

        FocusScope {
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.cancel()
            Keys.onReturnPressed: root.confirm()

            // macOS 27 alert: left-aligned title, then full-width capsule
            // buttons stacked with the action on top.
            Column {
                id: content
                x: Tokens.sheetPadding
                y: Tokens.sheetPaddingTop
                width: parent.width - Tokens.sheetPadding * 2
                spacing: Tokens.sheetSpacing

                Text {
                    x: Tokens.sheetTextInset
                    width: parent.width - Tokens.sheetTextInset * 2
                    text: root.title
                    wrapMode: Text.Wrap
                    color: Tokens.textPrimary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.sheetTitleSize
                    font.weight: Font.Bold
                }

                Column {
                    width: parent.width
                    spacing: Tokens.sheetButtonGap

                    Repeater {
                        model: [
                            { text: root.button, primary: true },
                            { text: "Cancel", primary: false }
                        ]

                        delegate: Rectangle {
                            id: btn
                            required property var modelData
                            width: parent.width
                            height: Tokens.sheetButtonHeight
                            radius: height / 2
                            color: modelData.primary ? Tokens.accent : Tokens.sheetButtonFill

                            Text {
                                anchors.centerIn: parent
                                text: btn.modelData.text
                                color: btn.modelData.primary ? Tokens.textOnAccent : Tokens.textPrimary
                                font.family: Tokens.fontFamily
                                font.pixelSize: Tokens.panelFontSize
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: btn.modelData.primary ? root.confirm() : root.cancel()
                            }
                        }
                    }
                }
            }
        }
    }
}
