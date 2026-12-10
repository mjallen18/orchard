pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import ".."

// Monochrome icon: the bundled SVGs have a hardcoded dark fill, so they are
// recoloured to `color` at render time. `recolor: false` keeps the source's
// own colours (full-colour tray icons — silhouetting those gives blobs).
// `name` is a file in ../icons; `source` overrides it (tray icon URLs).
IconImage {
    id: root

    property string name: ""
    property color color: Tokens.textPrimary
    property bool recolor: true

    implicitSize: Tokens.iconSize
    source: name !== "" ? Qt.resolvedUrl("../icons/" + name + ".svg") : ""

    layer.enabled: recolor
    layer.effect: MultiEffect {
        // Brighten to white first so colorization yields `color` itself,
        // not a dark multiple of it.
        brightness: 1.0
        colorization: 1.0
        colorizationColor: root.color
    }
}
