import QtQuick
import Quickshell.Hyprland
import "../lib/fullscreen.js" as F

// Which screens have an app in real fullscreen on the workspace they show:
// the menu bar is hidden behind it there, and pops down at the top edge
// (bar/BarReveal.qml). Hyprland toplevels' lastIpcObject carries each
// window's fullscreen state; it is refreshed on the events that change it.
Item {
    id: root

    // screen name -> true while an app is fullscreen on it.
    property var covered: ({})

    visible: false

    function on(name: string): bool {
        return root.covered[name] === true;
    }

    function rebuild() {
        // qmllint disable missing-property
        var ms = Hyprland.monitors.values;
        var tls = Hyprland.toplevels.values;
        // qmllint enable missing-property
        var mons = [];
        for (var i = 0; i < ms.length; i++) {
            var ws = ms[i].activeWorkspace;
            mons.push({ name: ms[i].name, workspace: ws ? ws.id : -1 });
        }
        var clients = [];
        for (var j = 0; j < tls.length; j++) {
            var o = tls[j].lastIpcObject || {};
            clients.push({
                fullscreen: o.fullscreen,
                workspace: o.workspace ? o.workspace.id : -1,
                mapped: o.mapped,
                hidden: o.hidden
            });
        }
        var next = F.covered(mons, clients);
        if (JSON.stringify(next) !== JSON.stringify(root.covered))
            root.covered = next;
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels();
        rebuildTimer.restart();
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            var n = event.name;
            if (n === "fullscreen" || n === "workspacev2" || n === "focusedmonv2"
                    || n === "openwindow" || n === "closewindow" || n === "movewindowv2"
                    || n === "activewindowv2" || n === "monitoraddedv2" || n === "monitorremoved") {
                Hyprland.refreshToplevels();
                rebuildTimer.restart();
            }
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
            o.changed2.connect(rebuildTimer.restart);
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

    Timer {
        id: rebuildTimer
        interval: 60
        onTriggered: root.rebuild()
    }
}
