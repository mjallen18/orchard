import QtQuick
import Quickshell.Io
import "../lib/services.js" as S

// One brightnessctl device. Polls only while `active` (Control Centre open) so
// external changes (brightness keys) show up; sets are coalesced so a slider
// drag runs a bounded number of processes.
Item {
    id: root

    // brightnessctl device name or glob; "" = the first backlight-class device.
    property string device: ""
    // Lowest percent a set will use (display: never fully dark).
    property int minPercent: 0
    // brightnessctl's -e curve for `value` and sets: 1 = linear, or
    // Tokens.displayExponent for the display, as the brightness keys use.
    property real exponent: 1
    property bool active: false

    // False until the device answered: the card hides itself on missing device.
    readonly property bool available: root._available
    readonly property real value: root._value
    // The device brightnessctl picked (resolves a glob); "" until it answered.
    readonly property string name: root._name
    property bool _available: false
    property string _name: ""
    property real _value: 0
    property var _pending: null

    visible: false

    function refresh() {
        if (!root.available && !root.active)
            return;
        if (!reader.running)
            reader.running = true;
    }

    // Shows the value at once; the process runs on the next throttle tick.
    function set(v) {
        root._value = Math.max(0, Math.min(1, v));
        root._pending = root._value;
        if (!throttle.running)
            throttle.start();
    }

    // Run any pending set now (slider released).
    function flush() {
        if (root._pending === null)
            return;
        if (setter.running) {
            throttle.restart();
            return;
        }
        var p = S.brightnessPercent(root._pending, root.minPercent);
        root._pending = null;
        setter.command = ["brightnessctl", "-e" + root.exponent].concat(S.brightnessSelector(root.device), ["set", p + "%"]);
        setter.running = true;
    }

    onActiveChanged: if (active) refresh()
    // One unguarded read so the card knows whether the device exists before
    // the Control Centre first opens.
    Component.onCompleted: reader.running = true

    Timer {
        id: throttle
        interval: 100
        onTriggered: root.flush()
    }

    Timer {
        // Picks up brightness keys pressed while the Control Centre is open
        // (backlight sysfs files don't notify).
        interval: 500
        repeat: true
        running: root.active
        onTriggered: root.refresh()
    }

    Process {
        id: reader
        command: ["brightnessctl", "-m", "-e" + root.exponent].concat(S.brightnessSelector(root.device), ["info"])
        stdout: StdioCollector {
            onStreamFinished: {
                var b = S.parseBrightness(text, root.exponent);
                root._available = b !== null;
                root._name = b !== null ? b.name : "";
                // Don't fight a drag or an in-flight set.
                if (b !== null && root._pending === null && !setter.running)
                    root._value = b.value;
            }
        }
    }

    Process {
        id: setter
    }
}
