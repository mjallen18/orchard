import QtQuick
import Quickshell
import "../bar"
import ".."
import "../lib/dock.js" as D
import "../lib/appmenu.js" as AppMenuLib

// Right-click menu of a Dock app: a bottom-anchored MenuSurface centred over
// the icon, just above the slab.
MenuSurface {
    id: root

    property var windows: null
    property var dockState: null
    property int slabHeight: 0
    property var app: null
    // Workspace the Dock's monitor shows (restores land there); null if unknown.
    property var workspaceId: null

    // Ask the Dock to launch an app so it bounces like a click.
    signal launchRequested(string key)

    fromBottom: true
    bottomMargin: slabHeight + Tokens.dockBottomGap + Tokens.dockMenuGap

    // `x`: icon centre in screen coordinates.
    function show(target, x) {
        root.app = target;
        root.model = D.menuModel(target, D.titleMap(root.windows ? root.windows.windows : []));
        // qmllint disable missing-property
        var maxX = root.screen ? root.screen.width - root.implicitWidth : x;
        // qmllint enable missing-property
        root.anchorX = D.clamp(x - root.implicitWidth / 2, 0, Math.max(0, maxX));
        root.open = true;
    }

    function run(lua) {
        if (lua)
            Quickshell.execDetached(["hyprctl", "eval", lua]);
    }

    onActivated: action => {
        var key = root.app ? root.app.key : "";
        var all = root.windows ? root.windows.windows : [];
        var kind = D.actionKind(action);
        var ws = root.workspaceId;
        if (kind === "focus") {
            var parked = all.filter(w => w.address === action.focus && (w.workspace === "special:minimized" || w.workspace === "special:hidden"));
            if (parked.length && ws !== null)
                root.run(D.restoreLua(action.focus, ws));
            else
                root.run(D.focusLua(action.focus));
        } else if (kind === "pin") {
            root.dockState.setPins(D.pin(root.dockState.pins, action.pin));
        } else if (kind === "unpin") {
            root.dockState.setPins(D.unpin(root.dockState.pins, action.unpin));
        } else if (kind === "showAll") {
            if (ws !== null)
                root.run(D.showAllLua(all, key, ws));
        } else if (kind === "hide" || kind === "quit") {
            var cls = D.appClass(all, key);
            if (cls !== "")
                root.run(AppMenuLib.actionLua(kind, cls));
        } else if (kind === "open") {
            root.launchRequested(action.open);
        }
    }
}
