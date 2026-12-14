import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/prefs.js" as P

// Applies Preferences' service keys (idle timers, Night Shift's temperature
// and schedule) through orchard-services ($ORCHARD_SERVICES,
// lib/serviceCmd.nix), which writes the state file the daemon's wrapper
// reads and restarts the daemon when it changed. All of them run at start
// (nothing happens when they equal what the daemon started with) and one
// service when one of its keys changes, a moment later so that dragging a
// slider restarts hypridle once. Without $ORCHARD_SERVICES `available` is
// false and the daemons keep their Nix values.
Item {
    id: root

    property var prefs: null
    readonly property string command: Quickshell.env("ORCHARD_SERVICES") ?? ""
    readonly property bool available: root.command !== ""

    // Services with a change waiting to be applied.
    property var _queue: []

    visible: false

    function apply(service) {
        if (!root.available || !root.prefs)
            return;
        if (root._queue.indexOf(service) < 0)
            root._queue = root._queue.concat([service]);
        settle.restart();
    }

    function applyAll() {
        Object.keys(P.SERVICE_ARGS).forEach(root.apply);
    }

    function _runNext() {
        if (run.running || root._queue.length === 0)
            return;
        var name = root._queue[0];
        root._queue = root._queue.slice(1);
        var call = P.serviceCalls(root.prefs.values).filter(function (c) {
            return c[0] === name;
        })[0];
        run.command = [root.command].concat(call);
        run.running = true;
    }

    Component.onCompleted: root.applyAll()

    Timer {
        id: settle
        interval: 800
        onTriggered: root._runNext()
    }

    Process {
        id: run
        stderr: StdioCollector {
            onStreamFinished: if (text !== "")
                console.warn("orchard-services:", text.trim())
        }
        onExited: root._runNext()
    }

    Connections {
        target: root.prefs
        function onSettingChanged(key) {
            var s = P.SCHEMA[key];
            if (s && s.route === "service")
                root.apply(s.service);
        }
    }
}
