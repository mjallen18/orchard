import QtQuick
import Quickshell.Hyprland
import ".."
import "../lib/prefs.js" as P

// Applies Preferences' compositor keys (key repeat, tracking speed, trackpad
// and mouse scrolling) to Hyprland through orchard.set_input: all of them at
// start and after every config reload (which puts back hyprland.lua's Nix
// values), and one when it changes.
Item {
    id: root

    property var prefs: null

    visible: false

    function applyAll() {
        if (root.prefs)
            HyprActions.run(P.compositorCalls(root.prefs.values));
    }

    Component.onCompleted: root.applyAll()

    Connections {
        target: root.prefs
        function onSettingChanged(key) {
            HyprActions.run(P.compositorCalls(root.prefs.values, key));
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root.applyAll();
        }
    }
}
