import QtQuick
import ".."

// The wallpaper fill: the fallback colour until the image loads, and again if
// it fails to load (missing or corrupt file).
Rectangle {
    id: root

    property url source: ""

    color: Tokens.wallpaperFallback

    Image {
        anchors.fill: parent
        // Not set until the surface has a size, or the picture is decoded at
        // full size first and again once the size settles.
        source: root.width > 0 && root.height > 0 ? root.source : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        // A failed load keeps status Error; the fallback shows through.
        visible: status === Image.Ready
        // Decode at the surface's pixel size, no larger.
        sourceSize.width: Math.ceil(root.width * Screen.devicePixelRatio)
        sourceSize.height: Math.ceil(root.height * Screen.devicePixelRatio)
    }
}
