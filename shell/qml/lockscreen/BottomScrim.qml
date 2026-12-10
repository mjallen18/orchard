import QtQuick
import ".."

// Soft dark gradient over the bottom of the screen, so the avatar and the
// password field stay legible over a bright wallpaper. Shared by the lock and
// login screens.
Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: Tokens.lockScrimHeight
    gradient: Gradient {
        GradientStop { position: 0.0; color: "transparent" }
        GradientStop { position: 1.0; color: Tokens.lockScrimColor }
    }
}
