.pragma library

// The screenshot toolbar (Cmd+Shift+5): its modes and options, and the
// orchard-screenshot command line they make (lib/screenshotCmd.nix). Pure.

// The toolbar's buttons: `cmd` is orchard-screenshot's mode.
var MODES = [
    { id: "screen", label: "Entire Screen", cmd: "full", record: false },
    { id: "window", label: "Window", cmd: "window", record: false },
    { id: "selection", label: "Selection", cmd: "area", record: false },
    { id: "record-screen", label: "Record Screen", cmd: "record-full", record: true },
    { id: "record-selection", label: "Record Selection", cmd: "record-area", record: true }
];

var DELAYS = [
    { value: 0, label: "None" },
    { value: 5, label: "5 seconds" },
    { value: 10, label: "10 seconds" }
];

var LOCATIONS = [
    { value: "pictures", label: "Pictures" },
    { value: "desktop", label: "Desktop" },
    { value: "documents", label: "Documents" },
    { value: "clipboard", label: "Clipboard" }
];

function mode(id) {
    for (var i = 0; i < MODES.length; i++)
        if (MODES[i].id === id)
            return MODES[i];
    return MODES[0];
}

function isRecording(id) {
    return mode(id).record;
}

// "Capture" or "Record", the toolbar's main button.
function actionLabel(id) {
    return isRecording(id) ? "Record" : "Capture";
}

function validLocation(v) {
    return LOCATIONS.some(function (l) { return l.value === v; });
}

// The command for `id` with the options {delay, to, pointer}; bad options
// fall back to the defaults. The leading sleep lets the toolbar fade out
// before the picture is taken.
function argv(id, opts) {
    var o = opts || {};
    var d = Number(o.delay);
    var delay = d >= 0 && d <= 30 ? Math.floor(d) : 0;
    var to = validLocation(o.to) ? o.to : "pictures";
    return ["sh", "-c", "sleep 0.3; exec orchard-screenshot \"$@\"", "sh", mode(id).cmd,
            "--delay", String(delay), "--to", to, o.pointer === true ? "--pointer" : "--no-pointer"];
}

// What the stop button runs.
function stopArgv() {
    return ["orchard-screenshot", "record-stop"];
}

// The pointer can only be in a screenshot, not a recording's setup.
function pointerApplies(id) {
    return !isRecording(id);
}
