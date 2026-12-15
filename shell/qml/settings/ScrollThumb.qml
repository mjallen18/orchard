import QtQuick
import ".."

// A thin overlay scrollbar for a Flickable, as on macOS: a rounded thumb at
// the right edge that shows while the view moves and fades out after. It
// takes no clicks (the wheel and dragging the content scroll).
Item {
    id: root

    property Flickable target: null

    readonly property real range: root.target ? root.target.contentHeight - root.target.height : 0

    width: 6
    visible: root.range > 1
    opacity: root.target && (root.target.moving || root.target.flicking) ? 1 : 0
    Behavior on opacity {
        NumberAnimation {
            duration: root.opacity > 0.5 ? 150 : 600
        }
    }

    Rectangle {
        width: parent.width
        radius: width / 2
        color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.4) : Qt.rgba(0, 0, 0, 0.35)
        readonly property real fraction: root.target ? Math.min(1, root.target.height / Math.max(1, root.target.contentHeight)) : 1
        height: Math.max(24, root.height * fraction)
        y: root.range > 0 && root.target ? (root.height - height) * Math.max(0, Math.min(1, root.target.contentY / root.range)) : 0
    }
}
