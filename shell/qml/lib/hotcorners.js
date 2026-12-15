.pragma library

// Hot corners (System Settings > Desktop & Dock): what pushing the pointer
// into a screen corner does. Pure.

// How long the pointer must rest in the corner, ms (macOS waits a moment so
// a slip past a window button does not fire).
var DWELL_MS = 300;

// After a corner fires it stays quiet this long, ms: opening a panel can make
// the compositor re-send enter/leave to the corner, which must not fire again
// (a toggle would close what it just opened).
var COOLDOWN_MS = 2000;

var CORNERS = [
    { id: "topLeft", label: "Top Left", key: "hotcorners.topLeft" },
    { id: "topRight", label: "Top Right", key: "hotcorners.topRight" },
    { id: "bottomLeft", label: "Bottom Left", key: "hotcorners.bottomLeft" },
    { id: "bottomRight", label: "Bottom Right", key: "hotcorners.bottomRight" }
];

// `argv` runs through the shell's own IPC (so panels close each other as they
// do from the key binds) or loginctl.
var ACTIONS = [
    { value: "none", label: "–", argv: [] },
    { value: "missioncontrol", label: "Mission Control", argv: ["qs", "ipc", "call", "missioncontrol", "toggle"] },
    { value: "notifications", label: "Notification Centre", argv: ["qs", "ipc", "call", "notifications", "toggle"] },
    { value: "spotlight", label: "Spotlight", argv: ["qs", "ipc", "call", "spotlight", "toggle"] },
    { value: "screenshot", label: "Screenshot Toolbar", argv: ["qs", "ipc", "call", "screenshot", "open"] },
    { value: "lock", label: "Lock Screen", argv: ["loginctl", "lock-session"] }
];

function values() {
    return ACTIONS.map(function (a) { return a.value; });
}

function action(value) {
    for (var i = 0; i < ACTIONS.length; i++)
        if (ACTIONS[i].value === value)
            return ACTIONS[i];
    return ACTIONS[0];
}

// The command for a corner's chosen action; [] for none or anything unknown.
function argv(value) {
    return action(value).argv.slice();
}

function corner(id) {
    for (var i = 0; i < CORNERS.length; i++)
        if (CORNERS[i].id === id)
            return CORNERS[i];
    return null;
}
