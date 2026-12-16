pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../lib/fullscreen.js" as F

// Over a fullscreen app the menu bar is hidden behind it. Resting the pointer
// on the screen's top edge brings it down again, as on macOS: this is the
// strip that notices (a thin transparent overlay, only there while an app is
// fullscreen on the screen), and Bar.qml puts itself on the overlay layer
// while `revealed`.
Scope {
    id: root

    property var screen: null
    // An app is fullscreen on this screen (services/Fullscreen.qml).
    property bool covered: false
    // The pointer has asked for the bar; cleared by release() or when the
    // fullscreen app goes away.
    property bool revealed: false

    function release() {
        root.revealed = false;
    }

    onCoveredChanged: if (!covered)
        root.revealed = false

    PanelWindow {
        screen: root.screen
        visible: root.covered && !root.revealed
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "orchard-barreveal"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        implicitHeight: 2
        anchors {
            top: true
            left: true
            right: true
        }

        HoverHandler {
            onHoveredChanged: hovered ? dwell.restart() : dwell.stop()
        }
    }

    Timer {
        id: dwell
        interval: F.REVEAL_DWELL_MS
        onTriggered: root.revealed = true
    }
}
