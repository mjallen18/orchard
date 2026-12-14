import QtQuick
import Quickshell
import Quickshell.Io

// Night Shift through orchard-nightshift (modules/home.nix), which drives
// hyprsunset. `available` is false when Night Shift is off in Nix (no
// command) or hyprsunset isn't running; Control Centre hides its button then.
Item {
    id: root

    property bool available: false
    property bool on: false

    visible: false

    function refresh() {
        if (!status.running)
            status.running = true;
    }

    function toggle() {
        root.on = !root.on;
        Quickshell.execDetached(["orchard-nightshift", root.on ? "on" : "off"]);
    }

    Component.onCompleted: root.refresh()

    Process {
        id: status
        command: ["orchard-nightshift", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                var t = text.trim();
                root.available = t === "on" || t === "off";
                root.on = t === "on";
            }
        }
        onExited: (code, exitStatus) => {
            if (code !== 0)
                root.available = false;
        }
    }
}
