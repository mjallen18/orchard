import QtQuick
import Quickshell.Wayland
import ".."
import "../lib/dock.js" as D

// A minimised window: live thumbnail of its surface with the app icon as a
// badge. Hyprland may not render windows parked on special:minimized; until
// the capture has content the app icon is shown at thumbnail size instead.
Item {
    id: root

    // {address, appKey}
    property var window: null
    // Quickshell Toplevel of the window, or null.
    property var toplevel: null
    property url icon: ""
    // Capture only while true (the Dock is visible).
    property bool live: false
    // System Settings > Desktop & Dock > Size.
    property int iconSize: Tokens.dockIconSize

    signal clicked

    readonly property int thumbWidth: Math.round(Tokens.dockThumbWidth * root.iconSize / Tokens.dockIconSize)
    width: root.thumbWidth
    height: root.iconSize + Tokens.dockDotGap + Tokens.dockDotSize

    readonly property var fitted: D.thumbSize(view.sourceSize.width, view.sourceSize.height,
        root.thumbWidth, root.iconSize)

    Item {
        id: frame
        width: root.fitted.width
        height: root.fitted.height
        x: (root.width - width) / 2
        y: root.iconSize - height

        ScreencopyView {
            id: view
            anchors.fill: parent
            captureSource: root.toplevel
            live: root.live && root.toplevel !== null
            visible: hasContent
        }

        Image {
            visible: !view.hasContent
            anchors.centerIn: parent
            width: root.iconSize
            height: width
            sourceSize.width: width
            sourceSize.height: height
            source: root.icon
            fillMode: Image.PreserveAspectFit
        }

        Rectangle {
            visible: view.hasContent
            anchors.fill: parent
            color: "transparent"
            radius: Tokens.dockThumbRadius
            border.width: 1
            border.color: Tokens.dockThumbBorder
        }

        Image {
            visible: view.hasContent
            width: Tokens.dockThumbBadgeSize
            height: width
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            sourceSize.width: width
            sourceSize.height: height
            source: root.icon
            fillMode: Image.PreserveAspectFit
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.clicked()
    }
}
