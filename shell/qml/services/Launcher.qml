import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".."
import "../lib/dock.js" as D
import "../lib/spotlight.js" as S

// Shared app launcher: the Dock and Spotlight both launch through here so a
// launch bounces in the Dock and lands in one recents list.
Item {
    id: root

    property var windows: null

    // key -> start time (ms) of launches still waiting for their window.
    property var launching: ({})
    // key -> epoch ms of the last launch (at most 50).
    property var recents: ({})

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/orchard"
    property string _pending: ""
    // A write is pending; a load must not overwrite the value being saved.
    property bool _dirty: false

    visible: false

    function pruneLaunches() {
        root.launching = D.pruneLaunches(root.launching, root.windows ? root.windows.windows : [],
            Date.now(), Tokens.dockLaunchTimeoutMs);
    }

    function launch(key) {
        if (!root.windows)
            return;
        var e = root.windows.entry(key);
        if (!e)
            return;
        e.execute();
        var now = Date.now();
        var l = Object.assign({}, root.launching);
        l[key] = now;
        root.launching = l;
        root._record(key, now);
    }

    // Brings an app forward: focus its next window; restore it when every
    // window is parked (to `workspaceId`, else the focused monitor's
    // workspace); launch it when it isn't running.
    function activate(key, workspaceId) {
        if (!root.windows)
            return;
        var all = root.windows.windows;
        var mine = (all || []).filter(w => w.appKey === key);
        if (!mine.length) {
            root.launch(key);
            return;
        }
        var live = mine.some(w => w.workspace !== "special:minimized" && w.workspace !== "special:hidden");
        var lua, ws, fw;
        if (live) {
            lua = D.focusLua(D.nextWindow(all, key, root.windows.focusedAddress));
        } else {
            ws = workspaceId;
            if (ws === undefined || ws === null) {
                // qmllint disable missing-property
                fw = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.activeWorkspace : null;
                // qmllint enable missing-property
                ws = fw ? fw.id : null;
            }
            if (ws === null)
                return;
            lua = mine.map(w => D.restoreLua(w.address, ws)).join(" ") + " " + D.focusLua(D.nextWindow(all, key, ""));
        }
        if (lua.trim() !== "")
            Quickshell.execDetached(["hyprctl", "eval", lua]);
    }

    function _record(key, now) {
        root.recents = S.recordLaunch(root.recents, key, now);
        root._dirty = true;
        root._pending = S.serializeRecents(root.recents);
        // Writes are queued behind mkdir so the first one finds the directory.
        if (!mkdir.running)
            mkdir.running = true;
    }

    Connections {
        target: root.windows
        function onWindowsChanged() { root.pruneLaunches(); }
    }

    // An app's own minimize button (e.g. the yellow traffic light) sends
    // xdg_toplevel.set_minimized; Hyprland only reports it, so park the
    // window here the same way Cmd+M does.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "minimized")
                return;
            var lua = D.minimizeLua(D.minimizeRequest(event.data));
            if (lua !== "")
                Quickshell.execDetached(["hyprctl", "eval", lua]);
        }
    }

    // Wakes up to expire launches that never produced a window.
    Timer {
        interval: Tokens.dockLaunchPollMs
        repeat: true
        running: Object.keys(root.launching).length > 0
        onTriggered: root.pruneLaunches()
    }

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.dir]
        onExited: file.setText(root._pending)
    }

    FileView {
        id: file
        path: root.dir + "/recents.json"
        printErrors: false // a missing file on first run is normal
        atomicWrites: true
        watchChanges: true
        onFileChanged: file.reload()
        onSaved: root._dirty = false
        onLoaded: {
            // A write is queued or in flight: our value wins over a stale read.
            if (root._dirty)
                return;
            root.recents = S.parseRecents(file.text());
        }
    }
}
