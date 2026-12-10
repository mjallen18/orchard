import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/notifications.js" as N

// Focus (do-not-disturb), owned once at ShellRoot and shared by the bar, the
// Control Centre and the notification server. Persisted so it survives a
// shell restart; a missing file means off.
Item {
    id: root

    readonly property bool on: root._on
    property bool _on: false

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
        root.setOn(!root._on);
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
