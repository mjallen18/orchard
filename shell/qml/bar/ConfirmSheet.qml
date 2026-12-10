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
    implicitHeight: content.implicitHeight + Tokens.sheetPadding * 2

    Rectangle {
        anchors.fill: parent
        radius: Tokens.panelRadius
        color: Tokens.menuTint
        border.width: 1
        border.color: Tokens.ccRim

        FocusScope {
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.cancel()
            Keys.onReturnPressed: root.confirm()

            Column {
                id: content
                x: Tokens.sheetPadding
                y: Tokens.sheetPadding
                width: parent.width - Tokens.sheetPadding * 2
                spacing: Tokens.sheetSpacing

                Text {
                    width: parent.width
                    text: root.title
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: Tokens.textPrimary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.sheetTitleSize
                    font.weight: Font.Bold
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Tokens.sheetSpacing

                    Repeater {
                        model: [
                            { text: "Cancel", primary: false },
                            { text: root.button, primary: true }
                        ]

                        delegate: Rectangle {
                            id: btn
                            required property var modelData
                            width: Math.max(Tokens.buttonMinWidth, label.implicitWidth + Tokens.menuItemPaddingX * 2)
                            height: Tokens.buttonHeight
                            radius: Tokens.buttonRadius
                            color: modelData.primary ? Tokens.accent : Tokens.buttonFill

                            Text {
                                id: label
                                anchors.centerIn: parent
                                text: btn.modelData.text
                                color: Tokens.textPrimary
                                font.family: Tokens.fontFamily
                                font.pixelSize: Tokens.panelFontSize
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
