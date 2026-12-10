import QtQuick
import ".."

// One Control Centre module in the macOS 26 style: a faint white fill over the
// compositor blur, a bright 1 px rim and a sheen fading down from the top.
// Children go inside; `radius` defaults to a capsule.
Rectangle {
    id: root

    radius: Math.min(width, height) / 2
    color: Tokens.ccCardFill
    border.width: 1
    border.color: Tokens.ccRim

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Tokens.ccSheen }
            GradientStop { position: 0.5; color: "transparent" }
        }
    }
}
