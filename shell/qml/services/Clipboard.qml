pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../lib/clipboard.js" as C

// Clipboard history (Spotlight: "clip"). With the preference
// clipboard.history on, wl-paste watches the clipboard and cliphist stores
// each text and image; nothing is recorded while it is off, and turning it
// off stops the watchers (the stored history stays until `cliphist wipe`).
Item {
    id: root

    visible: false

    property var prefs: null
    readonly property bool enabled: root.prefs !== null && root.prefs.values["clipboard.history"] === true

    // [{id, preview, binary}], newest first; filled by refresh().
    property var entries: []

    function refresh() {
        if (root.enabled && !lister.running)
            lister.running = true;
    }

    function copy(id) {
        var argv = C.copyArgv(id);
        if (argv.length > 0) {
            copier.command = argv;
            copier.running = true;
        }
    }

    onEnabledChanged: if (!root.enabled)
        root.entries = []

    Process {
        command: C.watchArgvs()[0]
        running: root.enabled
    }
    Process {
        command: C.watchArgvs()[1]
        running: root.enabled
    }
    Process {
        id: lister
        command: C.listArgv()
        stdout: StdioCollector {
            onStreamFinished: root.entries = C.parseList(text)
        }
    }
    Process {
        id: copier
    }
}
