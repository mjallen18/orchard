pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../lib/menu.js" as MenuLib

// Shared drop-down menu: a layer-shell window (not a PopupWindow) so the
// `orchard-menu` layer rule from hypr/base.lua applies and blurs it. Items are
// { label, separator, action, children? }; a submenu expands inline.
PanelWindow {
    id: root

    property var model: []
    property real anchorX: 0
    property bool open: false
    property string expanded: ""
    // Dock menus open upward from the bottom edge; bar menus drop from the top.
    property bool fromBottom: false
    property real bottomMargin: 0

    // Emitted (after the menu closes) with the clicked item's `action`.
    signal activated(var action)

    readonly property var rows: MenuLib.flatten(model, expanded)

    onOpenChanged: if (!open) expanded = ""

    // Stay mapped while the fade-out runs.
    visible: open || panel.opacity > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors {
        top: !root.fromBottom
        bottom: root.fromBottom
        left: true
    }
    // The linter has no member info for Quickshell's opaque Margins type.
    // qmllint disable missing-property
    margins {
        top: Tokens.barHeight + Tokens.menuTopGap
        left: root.anchorX
        bottom: root.bottomMargin
    }
    // qmllint enable missing-property
    implicitWidth: Tokens.menuMinWidth + Tokens.menuPaddingX * 2
    implicitHeight: column.implicitHeight + Tokens.menuPaddingY * 2 + Tokens.menuSlide

    HyprlandFocusGrab {
        windows: [root]
        active: root.open
        onCleared: root.open = false
    }

    Rectangle {
        id: panel
        width: parent.width
        height: parent.height - Tokens.menuSlide
        y: root.fromBottom ? (root.open ? Tokens.menuSlide : Tokens.menuSlide * 2)
            : (root.open ? 0 : -Tokens.menuSlide)
        opacity: root.open ? 1 : 0
        radius: Tokens.menuRadius
        color: Tokens.menuTint
        border.width: 1
        border.color: Tokens.ccRim

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }

        Column {
            id: column
            x: Tokens.menuPaddingX
            y: Tokens.menuPaddingY
            width: parent.width - Tokens.menuPaddingX * 2

            Repeater {
                model: root.rows

                delegate: Item {
                    id: row
                    required property var modelData
                    readonly property var item: modelData.item

                    width: column.width
                    height: item.separator ? Tokens.menuPaddingY * 2 + 1 : Tokens.menuItemHeight

                    Rectangle {
                        visible: row.item.separator
                        anchors.verticalCenter: parent.verticalCenter
                        x: Tokens.menuItemPaddingX
                        width: parent.width - Tokens.menuItemPaddingX * 2
                        height: 1
                        color: Tokens.separatorColor
                    }

                    Rectangle {
                        visible: !row.item.separator
                        anchors.fill: parent
                        radius: Tokens.menuItemRadius
                        color: mouse.containsMouse ? Tokens.accent : "transparent"

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            x: Tokens.menuItemPaddingX + row.modelData.depth * Tokens.submenuIndent
                            width: row.width - x - Tokens.menuItemPaddingX * (row.modelData.hasChildren ? 3 : 1)
                            elide: Text.ElideRight
                            text: row.item.label
                            color: Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.panelFontSize
                        }

                        Text {
                            visible: row.modelData.hasChildren
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: Tokens.menuItemPaddingX
                            text: row.modelData.expanded ? "⌄" : "›"
                            color: Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.panelFontSize
                        }

                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (row.modelData.hasChildren) {
                                    root.expanded = MenuLib.toggleExpanded(root.expanded, row.item.label);
                                } else {
                                    root.open = false;
                                    root.activated(row.item.action);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
