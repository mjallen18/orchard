pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import ".."
import "../controlcentre"
import "../services"
import "../lib/osd.js" as O

// Volume / brightness overlay: one Control Centre slider module under the
// menu bar at the top right, where macOS 27 shows it, on the focused monitor.
// The media keys still run wpctl / brightnessctl themselves (so they work
// with the shell down) and then call `osd flash <kind>` over IPC; this only
// reads the new value. Click-through, no keyboard focus.
PanelWindow {
    id: root

    // Hidden while any Control Centre is open: its sliders already show it.
    property bool suppressed: false
    property string kind: ""
    property bool shown: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var cardData: O.card(root.kind,
        root.sink && root.sink.audio ? root.sink.audio.volume : 0,
        root.sink && root.sink.audio ? root.sink.audio.muted : false,
        display.value, keyboard.value)

    function show(k) {
        if (!O.isKind(k) || root.suppressed)
            return;
        // On the monitor the user is working on.
        var name = "";
        // qmllint disable missing-property
        if (Hyprland.focusedMonitor)
            name = Hyprland.focusedMonitor.name;
        // qmllint enable missing-property
        var screens = Quickshell.screens;
        for (var i = 0; i < screens.length; i++) {
            if (screens[i].name === name) {
                root.screen = screens[i];
                break;
            }
        }
        root.kind = k;
        if (k === "display")
            display.refresh();
        else if (k === "keyboard")
            keyboard.refresh();
        root.shown = true;
        hideTimer.restart();
    }

    onSuppressedChanged: if (suppressed)
        root.shown = false

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    // Poll while shown so held keys (repeat) keep the track moving; a show
    // also reads at once.
    Brightness {
        id: display
        minPercent: 1
        exponent: Tokens.displayExponent
        active: root.shown && root.kind === "display"
    }
    Brightness {
        id: keyboard
        device: Tokens.keyboardBacklight
        active: root.shown && root.kind === "keyboard"
    }

    Timer {
        id: hideTimer
        interval: Tokens.osdTimeoutMs
        onTriggered: root.shown = false
    }

    visible: root.shown || card.opacity > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // Click-through: the overlay never takes the pointer.
    mask: Region {}
    anchors {
        top: true
        right: true
    }
    // qmllint disable missing-property
    margins {
        top: Tokens.barHeight + Tokens.ccTopGap
        right: Tokens.ccRightMargin
    }
    // qmllint enable missing-property
    implicitWidth: Tokens.ccWidth
    implicitHeight: card.height + Tokens.ccSlide

    SliderCard {
        id: card
        width: root.width
        title: root.cardData ? root.cardData.title : ""
        iconName: root.cardData ? root.cardData.icon : ""
        iconNameMax: root.cardData ? root.cardData.iconMax : ""
        value: root.cardData ? root.cardData.value : 0
        opacity: root.shown ? 1 : 0
        y: root.shown ? 0 : -Tokens.ccSlide

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.animMed
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Tokens.animMed
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
    }
}
