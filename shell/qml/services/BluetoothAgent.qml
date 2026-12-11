pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import Quickshell.Bluetooth
import "../lib/btagent.js" as B

// The BlueZ pairing agent. Quickshell registers none, so `pair()` alone
// only works for devices that need no code. This runs orchard-bt-agent
// (helpers/bt-agent, installed by the NixOS module) as a child process:
// it registers org.bluez.Agent1 as the default agent for the session user
// and passes each request here as a line of JSON. Requests wait in `queue`;
// System Settings > Bluetooth shows the first as a sheet and answers it.
//
// PINs and passkeys are never logged: lines from the helper are parsed,
// not printed, and answers go straight to its stdin.
Item {
    id: root

    visible: false

    // The helper on PATH; tests point this at a stand-in.
    property var command: ["orchard-bt-agent"]
    // Registered with bluetoothd.
    readonly property bool available: root._ready
    property var queue: []
    readonly property var current: root.queue.length > 0 ? root.queue[0] : null
    // A request arrived: shell.qml brings up System Settings > Bluetooth.
    signal requested

    property bool _ready: false
    property int _fails: 0

    function deviceFor(path) {
        // qmllint disable missing-property
        var ds = Bluetooth.devices.values;
        // qmllint enable missing-property
        for (var i = 0; i < ds.length; i++)
            if (ds[i].dbusPath === path)
                return ds[i];
        return null;
    }

    function nameFor(req) {
        if (!req)
            return "";
        var d = root.deviceFor(req.device);
        return d ? (d.name || d.deviceName || req.address) : req.address;
    }

    // Answer the current request (ok: pair/allow; value: the PIN or
    // passkey typed). Cancelling a shown code cancels the pairing.
    function answer(ok, value) {
        var r = root.current;
        if (!r)
            return;
        if (B.needsAnswer(r.kind)) {
            if (helper.running)
                helper.write(B.answerLine(r.id, ok, value));
        } else if (!ok) {
            var d = root.deviceFor(r.device);
            if (d && d.pairing)
                d.cancelPair();
        }
        root.queue = B.dropFirst(root.queue);
    }

    function _handle(line) {
        var m = B.parse(line);
        if (!m)
            return;
        switch (m.type) {
        case "ready":
            root._ready = true;
            root._fails = 0;
            break;
        case "error":
            // A D-Bus error name (no secrets).
            root._ready = false;
            console.warn("Bluetooth pairing agent not registered:", m.message);
            break;
        case "cancel":
            root.queue = B.dropIds(root.queue, m.ids);
            break;
        case "request": {
            const before = root.queue.length;
            root.queue = B.enqueue(root.queue, m);
            // Not for a shown code's updates (one per digit typed).
            if (root.queue.length > before)
                root.requested();
            break;
        }
        }
    }

    Component.onCompleted: helper.running = true

    Process {
        id: helper
        command: root.command
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => root._handle(line)
        }
        onExited: {
            root._ready = false;
            root.queue = [];
            root._fails++;
            respawn.interval = B.respawnDelay(root._fails);
            respawn.start();
        }
    }

    // A missing or crashed helper is retried, backing off to 5 minutes.
    Timer {
        id: respawn
        onTriggered: helper.running = true
    }

    // A code shown for the device to type ends once the device is paired
    // (bluetoothd cancels it if pairing fails instead).
    Timer {
        interval: 1000
        repeat: true
        running: root.queue.some(r => B.isDisplay(r.kind))
        onTriggered: root.queue = B.dropFinished(root.queue, path => {
            const d = root.deviceFor(path);
            return !d || d.paired;
        })
    }
}
