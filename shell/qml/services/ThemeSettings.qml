import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../lib/prefs.js" as P

// Applies Preferences' theme keys (System Settings > Appearance) to apps by
// running orchard-theme (lib/themeCmd.nix, $ORCHARD_THEME): at start, when
// one changes and after a Hyprland config reload (which puts back
// hyprland.lua's cursor). Without $ORCHARD_THEME (appearance.enable is
// false) it does nothing and `available` is false.
Item {
    id: root

    property var prefs: null
    readonly property string command: Quickshell.env("ORCHARD_THEME") ?? ""
    readonly property bool available: root.command !== ""
    property bool _again: false

    visible: false

    function apply() {
        if (!root.available || !root.prefs)
            return;
        // One run at a time; changes during a run apply once it ends.
        if (run.running) {
            root._again = true;
            return;
        }
        run.command = [root.command].concat(P.themeArgs(root.prefs.values));
        run.running = true;
    }

    Component.onCompleted: root.apply()

    Process {
        id: run
        stderr: StdioCollector {
            onStreamFinished: if (text !== "")
                console.warn("orchard-theme:", text.trim())
        }
        onExited: {
            if (root._again) {
                root._again = false;
                root.apply();
            }
        }
    }

    Connections {
        target: root.prefs
        function onSettingChanged(key) {
            if (P.SCHEMA[key] && P.SCHEMA[key].route === "theme")
                root.apply();
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root.apply();
        }
    }
}
