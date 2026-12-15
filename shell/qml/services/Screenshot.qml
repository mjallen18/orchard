pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../lib/screenshot.js" as S

// The screenshot toolbar's state and what it runs (orchard-screenshot, see
// lib/screenshotCmd.nix). The options are preferences keys screenshot.*, so
// the binds that run orchard-screenshot directly use them too. A recording
// belongs to the Process that started it: `recording` is true while it runs,
// and Stop (the menu bar button, Cmd+Shift+5 again) ends it through the
// script's pid file.
Item {
    id: root

    visible: false

    property var prefs: null
    property bool toolbarOpen: false
    // The toolbar's selected button (lib/screenshot.js MODES).
    property string mode: "screen"

    readonly property bool recording: recorder.running
    readonly property var options: ({
        delay: root.value("screenshot.delay", 0),
        to: root.value("screenshot.location", "pictures"),
        pointer: root.value("screenshot.pointer", false)
    })

    function value(key, fallback) {
        var v = root.prefs ? root.prefs.values[key] : undefined;
        return v === undefined || v === null ? fallback : v;
    }
    function setOption(key, v) {
        if (root.prefs)
            root.prefs.set(key, v);
    }

    // Cmd+Shift+5: opens the toolbar; during a recording it stops it.
    function toggleToolbar() {
        if (root.recording)
            root.stopRecording();
        else
            root.toolbarOpen = !root.toolbarOpen;
    }

    // Opens the toolbar and nothing else (hot corners): never closes it.
    function openToolbar() {
        if (!root.recording)
            root.toolbarOpen = true;
    }

    // The toolbar's main button: close it, then capture or record.
    function start() {
        var id = root.mode;
        root.toolbarOpen = false;
        if (S.isRecording(id)) {
            if (recorder.running)
                return;
            recorder.command = S.argv(id, root.options);
            recorder.running = true;
        } else {
            shot.command = S.argv(id, root.options);
            shot.running = true;
        }
    }

    function stopRecording() {
        stopper.command = S.stopArgv();
        stopper.running = true;
    }

    Process {
        id: shot
    }
    Process {
        id: recorder
    }
    Process {
        id: stopper
    }
}
