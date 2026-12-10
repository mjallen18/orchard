import QtQuick
import ".."

// The macOS menu-bar battery: a horizontal capsule filled to the charge level
// with a nub on the right. Drawn rather than an icon so the fill is exact.
Item {
    id: root

    // 0..1
    property real fraction: 1
    property bool charging: false
    property color color: Tokens.textPrimary

    // macOS 27 proportions (about 24 x 11 at the bar's scale).
    implicitWidth: 24
    implicitHeight: 11

    Rectangle {
        id: body
        width: parent.width - 2.5
        height: parent.height
        radius: 3.5
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.45)

        Rectangle {
            x: 2
            y: 2
            height: parent.height - 4
            width: Math.max(2, (parent.width - 4) * Math.max(0, Math.min(1, root.fraction)))
            radius: 1.8
            color: root.charging ? "#34c759" : root.fraction < 0.2 ? "#ff453a" : root.color
        }
    }
    Rectangle {
        anchors.left: body.right
        anchors.leftMargin: 1
        anchors.verticalCenter: parent.verticalCenter
        width: 1.5
        height: 4
        radius: 0.75
        color: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.45)
    }
}
