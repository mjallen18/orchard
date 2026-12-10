import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../lib/dock.js" as D

// Window source for the Dock: Hyprland toplevels flattened to plain objects,
// plus the desktop-entry list used to match them to apps. Only gathers;
// matching and layout decisions live in lib/dock.js.
Item {
    id: root

    // [{address, appId, appKey, title, workspace, focusHistoryId}]
    property var windows: []
    // Address of the most recently focused window ("" when none).
    readonly property string focusedAddress: root._focused
    // [{id, startupClass, name, icon}]; id has no ".desktop".
    property var entries: []
    property string _focused: ""

    visible: false

    function entry(key) {
        var e = DesktopEntries.byId(key);
        if (!e)
            e = DesktopEntries.byId(key + ".desktop");
        return e || null;
    }

    function iconFor(key) {
        var e = root.entry(key);
        if (e && e.icon)
            return Quickshell.iconPath(e.icon, "application-x-executable");
        return Quickshell.iconPath("application-x-executable");
    }

    function scheduleRebuild() {
        rebuildTimer.restart();
    }

    function rebuildEntries() {
        // qmllint disable missing-property
        var apps = DesktopEntries.applications.values;
        // qmllint enable missing-property
        var out = [];
        for (var i = 0; i < apps.length; i++) {
            out.push({
                id: String(apps[i].id).replace(/\.desktop$/, ""),
                startupClass: apps[i].startupClass,
                name: apps[i].name,
                icon: apps[i].icon
            });
        }
        root.entries = out;
    }

    function rebuild() {
        // qmllint disable missing-property
        var tls = Hyprland.toplevels.values;
        // qmllint enable missing-property
        var out = [];
        var focused = "";
        var best = Infinity;
        for (var i = 0; i < tls.length; i++) {
            var o = tls[i].lastIpcObject || {};
            if (!o.class && !o.initialClass)
                continue;
            var addr = String(tls[i].address);
            if (addr.indexOf("0x") !== 0)
                addr = "0x" + addr;
            var appId = o.class || o.initialClass;
            var fh = (o.focusHistoryID === undefined) ? 1000000 : o.focusHistoryID;
            out.push({
                address: addr,
                appId: appId,
                appKey: D.appKey(appId, root.entries),
                title: o.title || "",
                workspace: (o.workspace && o.workspace.name) ? o.workspace.name : "",
                focusHistoryId: fh
            });
            if (fh >= 0 && fh < best) {
                best = fh;
                focused = addr;
            }
        }
        root.windows = out;
        root._focused = focused;
    }

    Component.onCompleted: {
        rebuildEntries();
        Hyprland.refreshToplevels();
        // After a hot reload the toplevels (and their lastIpcObject) survive
        // unchanged, so no change signal fires: build from them right away.
        rebuildTimer.restart();
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            var n = event.name;
            if (n === "openwindow" || n === "closewindow" || n === "movewindowv2"
                    || n === "activewindowv2" || n === "windowtitlev2")
                debounce.restart();
        }
    }

    Connections {
        // qmllint disable missing-property
        target: Hyprland.toplevels
        // qmllint enable missing-property
        function onValuesChanged() { rebuildTimer.restart(); }
    }

    // refreshToplevels() is an async IPC round-trip that updates each
    // toplevel's lastIpcObject in place; rebuild once those changes land.
    Instantiator {
        // qmllint disable missing-property
        model: Hyprland.toplevels
        // qmllint enable missing-property
        onObjectAdded: function (i: int, o: var): void {
            // qmllint disable missing-property
            o.changed2.connect(root.scheduleRebuild);
            // qmllint enable missing-property
        }
        delegate: QtObject {
            id: watcher
            required property var modelData
            property var ipc: modelData.lastIpcObject
            signal changed2()
            onIpcChanged: changed2()
        }
    }

    Connections {
        // qmllint disable missing-property
        target: DesktopEntries.applications
        // qmllint enable missing-property
        function onValuesChanged() {
            root.rebuildEntries();
            rebuildTimer.restart();
        }
    }

    Timer {
        id: debounce
        interval: 50
        onTriggered: Hyprland.refreshToplevels()
    }

    Timer {
        id: rebuildTimer
        interval: 30
        onTriggered: root.rebuild()
    }
}
