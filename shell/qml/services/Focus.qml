import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/notifications.js" as N
import "../lib/appearance.js" as A

// Focus (do-not-disturb), owned once at ShellRoot and shared by the bar, the
// Control Centre and the notification server. Persisted so it survives a
// shell restart; a missing file means off.
Item {
    id: root

    // On by hand, or inside the schedule (Preferences focus.*) unless it was
    // switched off for the rest of this window.
    readonly property bool on: root._on || (root.scheduled && !root._suppressed)
    property bool _on: false
    property var prefs: null
    property int _now: root._minutes()
    readonly property bool scheduled: root.prefs !== null && root.prefs.values["focus.schedule"]
        && A.inWindow(root.prefs.values["focus.from"], root.prefs.values["focus.to"], root._now)
    // Switched off during a scheduled window: stays off until it ends.
    property bool _suppressed: false
    onScheduledChanged: if (!root.scheduled)
        root._suppressed = false

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/orchard"
    property string _pending: ""
    // A write is pending; a load must not overwrite the value being saved.
    property bool _dirty: false

    visible: false

    function setOn(b) {
        root._on = b;
        var text = N.serializeFocus(b);
        // Already what is on disk: nothing to write (an identical setText
        // never emits saved, which would leave _dirty stuck).
        if (!root._dirty && text === file.text())
            return;
        root._dirty = true;
        root._pending = text;
        // Writes are queued behind mkdir so the first one finds the directory.
        if (!mkdir.running)
            mkdir.running = true;
    }

    function toggle() {
        if (!root.on) {
            root._suppressed = false;
            root.setOn(true);
            return;
        }
        root.setOn(false);
        if (root.scheduled)
            root._suppressed = true;
    }

    function _minutes() {
        var d = new Date();
        return d.getHours() * 60 + d.getMinutes();
    }

    Timer {
        interval: 20000
        running: root.prefs !== null && root.prefs.values["focus.schedule"]
        repeat: true
        triggeredOnStart: true
        onTriggered: root._now = root._minutes()
    }

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.dir]
        onExited: file.setText(root._pending)
    }

    FileView {
        id: file
        path: root.dir + "/focus.json"
        printErrors: false // a missing file on first run is normal
        atomicWrites: true
        // Tiny file: block so a save can never cancel the initial read.
        blockLoading: true
        // A hand edit applies; our own write also fires this, and
        // re-reading what we just wrote is harmless.
        watchChanges: true
        onFileChanged: file.reload()
        onSaved: root._dirty = false
        onLoaded: {
            if (root._dirty)
                return;
            root._on = N.parseFocus(file.text());
        }
        // loadFailed: stay off.
    }
}
