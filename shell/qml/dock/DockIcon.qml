import QtQuick
import ".."

// One Dock app: icon, running dot, bounce and hover tooltip. Magnification
// grows the icon upwards from the slab baseline.
Item {
    id: root

    property string key: ""
    property url icon: ""
    property bool running: false
    property bool bouncing: false
    // Not `scale`: that is Item's own property.
    property real magnification: 1
    // System Settings > Desktop & Dock > Size.
    property int iconSize: Tokens.dockIconSize
    property string label: ""
    readonly property alias hovered: mouse.containsMouse

    signal clicked
    signal rightClicked
    // Drag in scene coordinates; only while `draggable`.
    property bool draggable: false
    readonly property bool dragActive: dragHandler.active
    signal dragStarted
    signal dragMoved(real x, real y)
    signal dragEnded
    signal dragCanceled
    // Hides the tooltip until the pointer moves (stale hover after a drop).
    property bool tipQuiet: false
    // Bright wallpaper under the Dock: dark running dot (Wallpaper.dockInkDark).
    property bool inkDark: false

    width: root.iconSize * root.magnification
    height: root.iconSize + Tokens.dockDotGap + Tokens.dockDotSize

    // Visual lift while bouncing.
    property real lift: 0

    Image {
        id: img
        width: root.iconSize * root.magnification
        height: width
        sourceSize.width: root.iconSize * Tokens.dockMagnifyScale
        sourceSize.height: root.iconSize * Tokens.dockMagnifyScale
        source: root.icon
        fillMode: Image.PreserveAspectFit
        x: 0
        y: root.iconSize - height - root.lift
    }

    Rectangle {
        visible: root.running
        width: Tokens.dockDotSize
        height: Tokens.dockDotSize
        radius: Tokens.dockDotSize / 2
        color: root.inkDark ? Tokens.dockDotColorDark : Tokens.dockDotColor
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
    }

    SequentialAnimation {
        running: root.bouncing
        loops: Animation.Infinite
        onRunningChanged: if (!running) root.lift = 0
        NumberAnimation {
            target: root
            property: "lift"
            to: Tokens.dockBounceHeight
            duration: Tokens.dockBounceMs / 2
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "lift"
            to: 0
            duration: Tokens.dockBounceMs / 2
            easing.type: Easing.InQuad
        }
    }

    Timer {
        id: tipTimer
        interval: Tokens.dockTooltipDelayMs
        running: mouse.containsMouse
    }

    // Menu material rather than clear glass, so the name reads over any wallpaper.
    Rectangle {
        id: tip
        color: Tokens.menuTint
        border.width: 1
        border.color: Tokens.ccRim
        visible: mouse.containsMouse && !tipTimer.running && !dragHandler.active && !root.tipQuiet && root.label !== ""
        radius: Tokens.dockTooltipHeight / 2
        height: Tokens.dockTooltipHeight
        width: tipText.implicitWidth + Tokens.dockTooltipPadX * 2
        anchors.horizontalCenter: parent.horizontalCenter
        // Above the (possibly magnified, possibly bouncing) icon.
        y: img.y - Tokens.dockTooltipGap - height

        Text {
            id: tipText
            anchors.centerIn: parent
            text: root.label
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.panelFontSize
        }
    }

    // Takes the exclusive grab once past the threshold, which cancels the
    // MouseArea's press, so a drag never clicks.
    Component.onDestruction: if (dragHandler.active) root.dragCanceled()

    DragHandler {
        id: dragHandler
        enabled: root.draggable
        target: null
        acceptedButtons: Qt.LeftButton
        dragThreshold: Tokens.dockDragThreshold
        onActiveChanged: {
            if (active) {
                root.dragStarted();
                root.dragMoved(centroid.scenePosition.x, centroid.scenePosition.y);
            }
        }
        // A release ungrabs; a stolen or cancelled grab must not commit.
        onGrabChanged: transition => {
            if (transition === PointerDevice.UngrabExclusive)
                root.dragEnded();
            else if (transition === PointerDevice.CancelGrabExclusive)
                root.dragCanceled();
        }
        onCentroidChanged: if (active) root.dragMoved(centroid.scenePosition.x, centroid.scenePosition.y)
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.rightClicked();
            else
                root.clicked();
        }
    }
}
