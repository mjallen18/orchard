pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../controlcentre"
import "../services"
import "../lib/switcher.js" as W

// Cmd+Tab switcher. Tab itself never reaches this surface (the Hyprland bind
// consumes it and calls next()/prev() over IPC); the surface is mapped from
// the first Tab on, fully transparent and click-through until the show delay
// elapses, purely so it holds exclusive keyboard focus and sees the release of
// the Cmd key.
PanelWindow {
    id: root

    property var windows: null

    property var st: W.initial()
    // Order snapshot taken on the first Tab; stable until the cycle ends.
    property var snapshot: []
    readonly property bool active: root.st.phase !== "idle"
    readonly property bool shown: root.st.phase === "shown"
    property bool hadFocus: false

    visible: root.active
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-switcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // Empty input region while pending so clicks still reach windows.
    mask: root.shown ? null : emptyMask

    Region {
        id: emptyMask
    }

    function focusedWorkspaceId() {
        // qmllint disable missing-property
        var m = Hyprland.focusedMonitor;
        var w = (m && m.activeWorkspace) ? m.activeWorkspace : Hyprland.focusedWorkspace;
        // qmllint enable missing-property
        return w ? w.id : null;
    }

    function pickScreen() {
        var name = "";
        // qmllint disable missing-property
        if (Hyprland.focusedMonitor)
            name = Hyprland.focusedMonitor.name;
        // qmllint enable missing-property
        var screens = Quickshell.screens;
        for (var i = 0; i < screens.length; i++)
            if (screens[i].name === name)
                return screens[i];
        return screens.length > 0 ? screens[0] : null;
    }

    function feed(event) {
        var count = root.snapshot.length;
        var r = W.step(root.st, event, count);
        root.st = r.state;
        if (r.action === "show") {
            // Nothing to do: shown flips with the state.
        } else if (r.action === "commit") {
            root.finish(true, r.index);
        } else if (r.action === "cancel") {
            root.finish(false, r.index);
        }
        if (root.st.phase === "idle") {
            showTimer.stop();
            safety.stop();
            root.snapshot = [];
        }
    }

    function finish(commit, index) {
        showTimer.stop();
        safety.stop();
        var entry = root.snapshot[index];
        root.snapshot = [];
        if (!commit || !entry || !root.windows)
            return;
        var lua = W.commitLua(entry, root.focusedWorkspaceId(), root.windows.windows);
        if (lua !== "")
            Quickshell.execDetached(["hyprctl", "eval", lua]);
    }

    function step(event) {
        if (!root.windows)
            return;
        if (root.st.phase === "idle") {
            var snap = W.order(root.windows.windows, root.windows.focusedAddress);
            if (snap.length === 0)
                return;
            root.snapshot = snap;
            var scr = root.pickScreen();
            if (scr)
                root.screen = scr;
            root.hadFocus = false;
            showTimer.restart();
        }
        root.feed(event);
        if (root.active)
            safety.restart();
    }

    function next() {
        root.step("next");
    }

    function prev() {
        root.step("prev");
    }

    // Cmd released, reported by Hyprland: the surface may not have had
    // keyboard focus yet to see it. Ignored once the cycle has ended.
    function release() {
        if (root.active)
            root.feed("release");
    }

    // Select and commit (click on an icon).
    function pick(index) {
        var r = W.step({
            phase: "shown",
            index: index
        }, "release", root.snapshot.length);
        root.st = r.state;
        root.finish(true, r.index);
    }

    Timer {
        id: showTimer
        interval: Tokens.switcherShowDelayMs
        onTriggered: root.feed("showTimer")
    }

    Timer {
        id: safety
        interval: Tokens.switcherSafetyMs
        onTriggered: root.feed("timeout")
    }

    // Cmd release arrives as a release of a modifier key with Ctrl no longer
    // held (Cmd maps to Ctrl here); see the device spike.
    FocusScope {
        id: keys
        anchors.fill: parent
        focus: true
        visible: true

        onActiveFocusChanged: {
            if (keys.activeFocus) {
                root.hadFocus = true;
            } else if (root.hadFocus && root.active) {
                root.hadFocus = false;
                root.feed("focusLost");
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.feed("esc");
                event.accepted = true;
            }
        }
        Keys.onReleased: event => {
            var k = event.key;
            var mod = k === Qt.Key_Control || k === Qt.Key_Meta || k === Qt.Key_Alt || k === Qt.Key_Super_L || k === Qt.Key_Super_R;
            if (mod && !(event.modifiers & Qt.ControlModifier)) {
                root.feed("release");
                event.accepted = true;
            }
        }

        // Click outside the card cancels.
        MouseArea {
            anchors.fill: parent
            enabled: root.shown
            onClicked: root.feed("esc")
        }

        GlassModule {
            id: card
            visible: root.shown
            radius: Tokens.switcherRadius
            readonly property int count: root.snapshot.length
            readonly property real avail: keys.width - Tokens.switcherEdgeMargin * 2 - Tokens.switcherPadding * 2
            // Shrink icons when the row would overflow.
            readonly property real iconSize: Math.max(Tokens.switcherMinIconSize, Math.min(Tokens.switcherIconSize, (card.avail - Math.max(0, card.count - 1) * Tokens.switcherSpacing) / Math.max(1, card.count)))
            width: card.count * card.iconSize + Math.max(0, card.count - 1) * Tokens.switcherSpacing + Tokens.switcherPadding * 2
            height: card.iconSize + Tokens.switcherPadding * 2 + label.height + Tokens.switcherLabelGap
            x: Math.round((keys.width - width) / 2)
            y: Math.round((keys.height - height) / 2)

            MouseArea {
                anchors.fill: parent
            }

            Row {
                x: Tokens.switcherPadding
                y: Tokens.switcherPadding
                spacing: Tokens.switcherSpacing

                Repeater {
                    model: root.snapshot

                    delegate: Item {
                        id: cell
                        required property var modelData
                        required property int index
                        width: card.iconSize
                        height: card.iconSize

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -Math.round(Tokens.switcherSpacing / 2)
                            radius: Tokens.switcherSelectRadius
                            color: Tokens.switcherSelectColor
                            visible: cell.index === root.st.index
                        }

                        Image {
                            anchors.fill: parent
                            source: root.windows ? String(root.windows.iconFor(cell.modelData.key)) : ""
                            sourceSize: Qt.size(Tokens.switcherIconSize, Tokens.switcherIconSize)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            opacity: cell.modelData.parked ? 0.6 : 1
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.pick(cell.index)
                        }
                    }
                }
            }

            Text {
                id: label
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(Tokens.switcherPadding / 2)
                color: Tokens.switcherLabelColor
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.switcherLabelFont
                font.weight: Font.Medium
                text: {
                    var e = root.snapshot[root.st.index];
                    if (!e)
                        return "";
                    var d = root.windows ? root.windows.entry(e.key) : null;
                    return d && d.name ? d.name : e.key;
                }
            }
        }
    }
}
