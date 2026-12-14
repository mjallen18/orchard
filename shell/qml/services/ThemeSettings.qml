import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../lib/prefs.js" as P
import "../lib/appearance.js" as A

// System Settings > Appearance. `dark` is the mode in effect (Auto by its
// schedule, re-checked every minute) and `accentName` the accent; shell.qml
// binds Tokens to them. Apps get the theme keys from orchard-theme
// (lib/themeCmd.nix, $ORCHARD_THEME): at start, when one changes, when Auto
// switches and after a Hyprland config reload (which puts back
// hyprland.lua's cursor). Without $ORCHARD_THEME (appearance.enable is
// false) apps are left alone and `available` is false.
Item {
    id: root

    property var prefs: null
    // False in the lock screen: it only follows the mode, the session's
    // shell themes the apps.
    property bool appliesToApps: true
    readonly property string command: Quickshell.env("ORCHARD_THEME") ?? ""
    readonly property bool available: root.appliesToApps && root.command !== ""

    // Minutes after midnight, kept current while the mode is Auto.
    property int _now: root._minutes(new Date())
    readonly property string mode: root.prefs ? root.prefs.values["appearance.mode"] : "dark"
    readonly property bool dark: root.prefs
        ? A.isDark(root.mode, root.prefs.values["appearance.auto.light"], root.prefs.values["appearance.auto.dark"],
                   root._now)
        : true
    readonly property string accentName: root.prefs ? root.prefs.values["appearance.accent"] : "blue"
    property bool _again: false

    visible: false

    function _minutes(d) {
        return d.getHours() * 60 + d.getMinutes();
    }

    function apply() {
        if (!root.available || !root.prefs)
            return;
        // One run at a time; changes during a run apply once it ends.
        if (run.running) {
            root._again = true;
            return;
        }
        run.command = [root.command].concat(P.themeArgs(root.prefs.values, root.dark));
        run.running = true;
    }

    Component.onCompleted: root.apply()
    onDarkChanged: root.apply()

    // Wakes on each whole minute while the mode is Auto (after a suspend
    // too: every tick reads the clock again).
    Timer {
        id: tick
        running: root.mode === "auto"
        interval: A.msToNextMinute(new Date())
        onTriggered: {
            root._now = root._minutes(new Date());
            tick.interval = A.msToNextMinute(new Date());
            tick.restart();
        }
        onRunningChanged: if (running)
            root._now = root._minutes(new Date())
    }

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
            // The mode goes through `dark`: switching to Auto while it is
            // already that mode changes nothing for apps.
            if (key !== "appearance.mode" && P.SCHEMA[key] && P.SCHEMA[key].route === "theme")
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
