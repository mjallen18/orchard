pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../lib/menu.js" as MenuLib

// Shared drop-down menu: a layer-shell window (not a PopupWindow) so the
// `orchard-menu` layer rule from hypr/base.lua applies and blurs it. Items are
// { label, separator, action, children?, disabled?, checked? }; a submenu
// expands inline, a disabled item is dimmed and inert, and `checked` (true or
// false) marks a checkable item, drawn with a checkmark when true.
PanelWindow {
    id: root

    property var model: []
    property real anchorX: 0
    property bool open: false
    property string expanded: ""
    // Width of the item column; menus with long labels set it from their text.
    property real contentWidth: Tokens.menuMinWidth
    // Dock menus open upward from the bottom edge; bar menus drop from the top.
    property bool fromBottom: false
    property real bottomMargin: 0
    // Distance from the top edge; bar menus drop just below the bar, the
    // desktop menu opens at the pointer.
    property real topMargin: Tokens.barHeight + Tokens.menuTopGap

    // Emitted (after the menu closes) with the clicked item's `action`.
    signal activated(var action)

    readonly property var rows: MenuLib.flatten(model, expanded)
    readonly property real checkGutter: MenuLib.hasCheckable(model) ? Tokens.menuCheckGutter : 0

    // When the menu last closed (for reopenAllowed).
    property real closedAt: 0

    onOpenChanged: if (!open) {
        expanded = "";
        closedAt = Date.now();
    }

    // Close when open; open (if there is anything to show) unless the click
    // calling this is the one whose press just closed the menu.
    function toggle() {
        if (open)
            open = false;
        else if (model.length > 0 && MenuLib.reopenAllowed(closedAt, Date.now(), Tokens.reopenGuardMs))
            open = true;
    }

    // Stay mapped while the fade-out runs.
    visible: open || panel.opacity > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    // The keyboard while open, as other panels take it, so Escape closes the
    // menu instead of reaching the app behind it.
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: !root.fromBottom
        bottom: root.fromBottom
        left: true
    }
    // The linter has no member info for Quickshell's opaque Margins type.
    // qmllint disable missing-property
    margins {
        top: root.topMargin
        left: root.anchorX
        bottom: root.bottomMargin
    }
    // qmllint enable missing-property
    implicitWidth: root.contentWidth + Tokens.menuPaddingX * 2
    implicitHeight: column.implicitHeight + Tokens.menuPaddingY * 2 + Tokens.menuSlide

    HyprlandFocusGrab {
        windows: [root]
        active: root.open
        onCleared: root.open = false
    }

    Rectangle {
        id: panel
        // Inert once closing. While the menu holds its focus grab, Hyprland
        // sends a press anywhere outside it to the surface the pointer was
        // last on (this menu, when an item was hovered), then clears the
        // grab; the release that follows must not fire that item.
        enabled: root.open
        focus: root.open
        Keys.onEscapePressed: root.open = false
        width: parent.width
        height: parent.height - Tokens.menuSlide
        y: root.fromBottom ? (root.open ? Tokens.menuSlide : Tokens.menuSlide * 2)
            : (root.open ? 0 : -Tokens.menuSlide)
        opacity: root.open ? 1 : 0
        radius: Tokens.menuRadius
        color: Tokens.menuTint
        border.width: 1
        border.color: Tokens.menuRim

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
                    readonly property bool inert: item.disabled === true

                    width: column.width
                    height: item.separator ? Tokens.menuSeparatorHeight : Tokens.menuItemHeight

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
                        color: mouse.containsMouse && !row.inert ? Tokens.accent : "transparent"

                        Text {
                            visible: row.item.checked === true
                            anchors.verticalCenter: parent.verticalCenter
                            x: Tokens.menuItemPaddingX + row.modelData.depth * Tokens.submenuIndent
                            text: "✓"
                            color: row.inert ? Tokens.textSecondary : mouse.containsMouse ? Tokens.textOnAccent : Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.panelFontSize
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            x: Tokens.menuItemPaddingX + root.checkGutter + row.modelData.depth * Tokens.submenuIndent
                            width: row.width - x - Tokens.menuItemPaddingX * (row.modelData.hasChildren ? 3 : 1)
                            elide: Text.ElideRight
                            text: row.item.label
                            color: row.inert ? Tokens.textSecondary : mouse.containsMouse ? Tokens.textOnAccent : Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.panelFontSize
                        }

                        Text {
                            visible: row.modelData.hasChildren
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: Tokens.menuItemPaddingX
                            text: row.modelData.expanded ? "⌄" : "›"
                            color: mouse.containsMouse && !row.inert ? Tokens.textOnAccent : Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.panelFontSize
                        }

                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            enabled: !row.inert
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
