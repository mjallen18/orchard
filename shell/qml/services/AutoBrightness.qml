import QtQuick
import Quickshell.Io
import "../lib/autobrightness.js" as AB

// Automatic display brightness from the ambient light sensor, through
// iio-sensor-proxy (`monitor-sensor --light` prints a line per change, so
// nothing polls the sensor). Each second it compares the smoothed light
// level's target with the backlight and eases toward it. A change it did not
// make (brightness keys, a slider) is the user's preference: it is learned
// as an offset on the curve, as macOS does. While hypridle has the display
// dimmed (`idle`, set over IPC) it neither adjusts nor learns.
Item {
    id: root

    property var desktopState: null
    readonly property bool engaged: root.desktopState !== null && root.desktopState.autoBrightness
    property bool idle: false
    // Settings > Displays is showing: run the sensor so the pane can offer
    // the switch and show the light level even while automatic is off.
    property bool watching: false
    // The keyboard backlight in low light (services/KeyboardBacklight)
    // reads `lux` too.
    readonly property bool keyboardEngaged: root.desktopState !== null && root.desktopState.autoKeyboard
    readonly property bool wantSensor: root.engaged || root.watching || root.keyboardEngaged

    // A sensor answered; -1 lux until the first reading.
    readonly property bool available: root._sensor
    readonly property real lux: root._log < 0 ? -1 : AB.fromLog(root._log)

    property bool _sensor: false
    property real _log: -1
    property string _device: ""
    property int _max: 0
    // What we last asked the backlight for; -1 = take the next reading as
    // the baseline without learning from it.
    property real _lastSet: -1
    property real _goal: -1
    // Quiet period after our own steps, while the backlight catches up.
    property double _settleUntil: 0
    // A level that differed from _lastSet on the previous tick: a manual
    // change is learned only when two readings a second apart agree.
    property real _candidate: -1

    visible: false

    function rebaseline() {
        root._lastSet = -1;
        root._goal = -1;
        root._candidate = -1;
        ramp.stop();
    }

    function syncSensor() {
        if (root.wantSensor && !sensor.running)
            sensor.running = true;
        else if (!root.wantSensor && sensor.running)
            sensor.running = false;
    }

    onIdleChanged: rebaseline()
    onEngagedChanged: rebaseline()
    onWantSensorChanged: syncSensor()
    Component.onCompleted: syncSensor()

    // Linear (no exponent): the curve here works on raw sysfs levels.
    Brightness {
        id: display
        minPercent: 1
    }

    // Device name and max, once: the level is then read from sysfs without
    // starting a process. `brightness` (the requested level), not
    // actual_brightness, which lags while the panel fades in hardware.
    Process {
        id: info
        running: root.engaged && root._device === ""
        command: ["brightnessctl", "-m", "-c", "backlight", "info"]
        stdout: StdioCollector {
            id: infoOut
            onStreamFinished: {
                var i = AB.parseInfo(infoOut.text);
                if (i) {
                    root._device = i.device;
                    root._max = i.max;
                }
            }
        }
    }

    FileView {
        id: actual
        path: root._device !== "" ? "/sys/class/backlight/" + root._device + "/brightness" : ""
        // Read synchronously on reload(); sysfs files don't notify.
        blockLoading: true
        printErrors: false
    }

    function readActual() {
        try {
            actual.reload();
            return parseInt(actual.text(), 10);
        } catch (e) {
            return 0;
        }
    }

    Process {
        id: sensor
        command: ["monitor-sensor", "--light"]
        stdout: SplitParser {
            onRead: line => {
                var r = AB.parseMonitorLine(line);
                if (!r)
                    return;
                if (r.sensor !== undefined)
                    root._sensor = r.sensor;
                if (r.lux !== undefined) {
                    root._sensor = true;
                    root._log = AB.smooth(root._log, r.lux);
                }
            }
        }
        // iio-sensor-proxy restarted or monitor-sensor is missing: retry.
        onExited: if (root.wantSensor)
            restart.start()
    }

    Timer {
        id: restart
        interval: 5000
        onTriggered: root.syncSensor()
    }

    Timer {
        id: tick
        interval: 1000
        repeat: true
        running: root.engaged && !root.idle && root._sensor && root._max > 0
        onTriggered: {
            if (root._log < 0 || Date.now() < root._settleUntil)
                return;
            var raw = root.readActual();
            if (!(raw > 0))
                return; // display off or unreadable: leave it alone
            var now = raw / root._max;
            var l = root.lux;
            if (AB.changedByUser(now, root._lastSet)) {
                ramp.stop();
                if (root._candidate >= 0 && Math.abs(now - root._candidate) <= 0.01) {
                    root.desktopState.setBrightnessOffset(AB.learn(now, l));
                    root._lastSet = now;
                    root._candidate = -1;
                } else {
                    root._candidate = now;
                }
                return;
            }
            root._candidate = -1;
            if (root._lastSet < 0)
                root._lastSet = now;
            var goal = AB.target(l, root.desktopState.brightnessOffset);
            if (!ramp.running && AB.needsChange(now, goal)) {
                root._goal = goal;
                ramp.start();
            }
        }
    }

    // Eases toward the goal: 1% every 200 ms (5% a second), like macOS's
    // slow adjustment rather than a jump.
    Timer {
        id: ramp
        interval: 200
        repeat: true
        onTriggered: {
            if (root._goal < 0 || root._lastSet < 0 || root.idle) {
                stop();
                return;
            }
            var next = AB.step(root._lastSet, root._goal, 0.01);
            display.set(next);
            root._lastSet = next;
            root._settleUntil = Date.now() + 600;
            if (next === root._goal)
                stop();
        }
    }
}
