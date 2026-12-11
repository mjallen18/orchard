pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Where a dragged window will snap if dropped now (macOS 15 tiling's
// outline). Hyprland's drag handler in hypr/base.lua works out the zone and
// sends its box over IPC (`snap preview` / `snap clear`); this only draws
// it. Click-through, no keyboard focus.
PanelWindow {
    id: root

    property bool shown: false
    // Box in the screen's own coordinates.
    property rect box: Qt.rect(0, 0, 0, 0)
    // Messages carry a rising number; an older one arriving late is dropped.
    // Hyprland restarts the count at 1 when its config reloads.
    property int seq: 0

    function fresh(n) {
        return n > root.seq || n === 1;
    }

    // Global logical box on monitor `monitor`.
    function preview(n, monitor, x, y, w, h) {
        if (!root.fresh(n))
            return;
        root.seq = n;
        var scr = null;
        var screens = Quickshell.screens;
        for (var i = 0; i < screens.length; i++)
            if (screens[i].name === monitor)
                scr = screens[i];
        if (!scr)
            return;
        var moved = root.screen !== scr;
        root.screen = scr;
        root.box = Qt.rect(x - scr.x, y - scr.y, w, h);
        // A first box (or one on another screen) appears in place; a change
        // of zone glides there.
        frame.glide = root.shown && !moved;
        root.shown = true;
    }

    function clear(n) {
        if (!root.fresh(n))
            return;
        root.seq = n;
        root.shown = false;
    }

    visible: root.shown || frame.opacity > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-snap"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Rectangle {
        id: frame
        property bool glide: false
        x: root.box.x + Tokens.snapPreviewInset
        y: root.box.y + Tokens.snapPreviewInset
        width: Math.max(0, root.box.width - Tokens.snapPreviewInset * 2)
        height: Math.max(0, root.box.height - Tokens.snapPreviewInset * 2)
        radius: Tokens.snapPreviewRadius
        color: Tokens.snapPreviewFill
        border.width: 1
        border.color: Tokens.snapPreviewBorder
        opacity: root.shown ? 1 : 0
        scale: root.shown ? 1 : Tokens.snapPreviewStartScale

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
        Behavior on x {
            enabled: frame.glide
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
        Behavior on y {
            enabled: frame.glide
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
        Behavior on width {
            enabled: frame.glide
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
        Behavior on height {
            enabled: frame.glide
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
    }
}
