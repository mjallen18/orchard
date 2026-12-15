pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../lib/hotcorners.js" as H

// Hot corners for one screen: four tiny transparent layer windows in the
// corners. Resting the pointer in one for lib/hotcorners.js DWELL_MS runs the
// action chosen in System Settings > Desktop & Dock (preferences
// hotcorners.*); a corner set to none has no window at all, so it never
// takes a click.
Scope {
    id: root

    property var screen: null
    property var prefs: null
    // Off while a fullscreen app or the lock is up (set by the owner).
    property bool enabled: true

    Variants {
        model: H.CORNERS

        PanelWindow {
            id: win
            required property var modelData

            readonly property string choice: root.prefs ? String(root.prefs.values[win.modelData.key] ?? "none") : "none"

            screen: root.screen
            visible: root.enabled && win.choice !== "none" && H.argv(win.choice).length > 0
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "orchard-hotcorner"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            implicitWidth: 4
            implicitHeight: 4
            anchors {
                top: win.modelData.id.indexOf("top") === 0
                bottom: win.modelData.id.indexOf("bottom") === 0
                left: win.modelData.id.indexOf("Left") > 0
                right: win.modelData.id.indexOf("Right") > 0
            }

            // Once per visit: leaving and coming back fires again.
            property bool fired: false
            property double lastFire: 0

            Timer {
                id: dwell
                interval: H.DWELL_MS
                onTriggered: {
                    win.fired = true;
                    if (Date.now() - win.lastFire < H.COOLDOWN_MS)
                        return;
                    win.lastFire = Date.now();
                    Quickshell.execDetached(H.argv(win.choice));
                }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
                onContainsMouseChanged: {
                    if (containsMouse && !win.fired) {
                        dwell.restart();
                    } else if (!containsMouse) {
                        dwell.stop();
                        win.fired = false;
                    }
                }
            }
        }
    }
}
