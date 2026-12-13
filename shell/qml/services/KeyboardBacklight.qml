import QtQuick
import Quickshell.Io
import ".."
import "../lib/autobrightness.js" as AB

// The keyboard backlight in low light (System Settings > Displays, macOS's
// "Adjust keyboard brightness in low light"): the keys light at the learned
// level when the room is dark and turn off when it is bright, with a
// hysteresis band between Tokens.kbdOnLux and kbdOffLux. The light level
// comes from services/AutoBrightness, which runs the sensor while this is on.
//
// A change it did not make (brightness keys, a slider) is the user's: a lit
// level becomes the level for the dark, and either way it is left alone
// until the room crosses the band. While hypridle has the session idle
// (`idle`, from `qs ipc call brightness setIdle`) the keys fade off, and
// they come back to where they were on resume; nothing is learned meanwhile.
Item {
    id: root

    property var desktopState: null
    // services/AutoBrightness: `lux` (-1 until the first reading) and `available`.
    property var light: null
    property bool idle: false
    readonly property bool engaged: root.desktopState !== null && root.desktopState.autoKeyboard
        && root.light !== null && root.light.available && kbd.available

    // null until the first reading decides it; then whether the room is dark.
    property var _lit: null
    property real _lastSet: -1
    property real _goal: -1
    property real _candidate: -1
    // A manual change holds until the room crosses the band.
    property bool _override: false
    property real _resume: -1
    property double _settleUntil: 0
    property int _max: 0

    visible: false

    function rebaseline() {
        root._lastSet = -1;
        root._candidate = -1;
        ramp.stop();
    }

    function readActual() {
        try {
            actual.reload();
            const v = parseInt(actual.text(), 10);
            return isNaN(v) ? -1 : v;
        } catch (e) {
            return -1;
        }
    }

    function fadeTo(goal) {
        root._goal = goal;
        if (!ramp.running)
            ramp.start();
    }

    onEngagedChanged: {
        root._lit = null;
        root._override = false;
        root.rebaseline();
    }
    onIdleChanged: {
        if (!root.engaged || root._max <= 0)
            return;
        var raw = root.readActual();
        if (raw < 0)
            return;
        root._candidate = -1;
        root._lastSet = raw / root._max;
        if (root.idle) {
            root._resume = root._lastSet;
            root.fadeTo(0);
        } else if (root._resume >= 0) {
            root.fadeTo(root._resume);
            root._resume = -1;
        }
    }

    Brightness {
        id: kbd
        device: Tokens.keyboardBacklight
    }

    FileView {
        id: maxFile
        path: kbd.name !== "" ? "/sys/class/leds/" + kbd.name + "/max_brightness" : ""
        blockLoading: true
        printErrors: false
        onLoaded: {
            var m = parseInt(maxFile.text(), 10);
            root._max = m > 0 ? m : 0;
        }
    }
    FileView {
        id: actual
        path: kbd.name !== "" ? "/sys/class/leds/" + kbd.name + "/brightness" : ""
        // Read synchronously on reload(); sysfs files don't notify.
        blockLoading: true
        printErrors: false
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.engaged && !root.idle && root._max > 0
        onTriggered: {
            var lux = root.light.lux;
            if (lux < 0 || Date.now() < root._settleUntil || ramp.running)
                return;
            var raw = root.readActual();
            if (raw < 0)
                return;
            var now = raw / root._max;
            var lit = AB.kbdLit(root._lit, lux, Tokens.kbdOnLux, Tokens.kbdOffLux);
            if (root._lit !== null && lit !== root._lit)
                root._override = false;
            root._lit = lit;

            if (AB.changedByUser(now, root._lastSet)) {
                // Two readings a second apart must agree (a key held down).
                if (root._candidate >= 0 && Math.abs(now - root._candidate) <= 0.01) {
                    const level = AB.kbdLearn(now);
                    if (level !== null)
                        root.desktopState.setKeyboardLevel(level);
                    root._override = true;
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
            if (root._override)
                return;
            var goal = AB.kbdTarget(lit, root.desktopState.keyboardLevel);
            if (Math.abs(goal - now) > 0.02)
                root.fadeTo(goal);
        }
    }

    // About a second from off to full, like macOS's fade.
    Timer {
        id: ramp
        interval: 100
        repeat: true
        onTriggered: {
            if (root._goal < 0 || root._lastSet < 0) {
                stop();
                return;
            }
            var next = AB.step(root._lastSet, root._goal, 0.1);
            kbd.set(next);
            root._lastSet = next;
            root._settleUntil = Date.now() + 600;
            if (next === root._goal) {
                kbd.flush();
                stop();
            }
        }
    }
}
