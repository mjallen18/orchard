import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/dock.js" as D

// Persisted Dock preferences (pins, magnification, auto-hide, icon size). The file is
// only written by the setters, never to seed defaults.
Item {
    id: root

    property var pins: D.DEFAULT_PINS.slice()
    property bool magnify: false
    property bool autohide: false
    property int iconSize: D.ICON_SIZE_DEFAULT

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/orchard"
    property string _pending: ""
    // A write is pending; a load must not overwrite the value being saved.
    property bool _dirty: false

    visible: false

    function setPins(p) {
        root.pins = p;
        root._save();
    }

    function setMagnify(b) {
        root.magnify = b;
        root._save();
    }

    function setAutohide(b) {
        root.autohide = b;
        root._save();
    }

    // `save: false` previews (a slider drag); the release saves.
    function setIconSize(v, save) {
        root.iconSize = D.clampIconSize(v);
        if (save !== false)
            root._save();
    }

    function _save() {
        var text = D.serializeState({ pins: root.pins, magnify: root.magnify, autohide: root.autohide, iconSize: root.iconSize });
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

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.dir]
        onExited: file.setText(root._pending)
    }

    FileView {
        id: file
        path: root.dir + "/dock.json"
        printErrors: false // a missing file on first run is normal
        atomicWrites: true
        // Hand edits while running are picked up; our own write also fires
        // this, and re-reading what we just wrote is harmless.
        watchChanges: true
        onFileChanged: file.reload()
        onSaved: root._dirty = false
        onLoaded: {
            // A write is queued or in flight: our value wins over a stale read.
            if (root._dirty)
                return;
            var s = D.parseState(file.text());
            root.pins = s.pins;
            root.magnify = s.magnify;
            root.autohide = s.autohide;
            root.iconSize = s.iconSize;
        }
        // loadFailed: keep the defaults above.
    }
}
