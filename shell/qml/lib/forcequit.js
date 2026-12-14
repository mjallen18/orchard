.pragma library

// Pure logic for the Force Quit sheet (Cmd+Option+Esc). No QML types, so it
// is unit-tested.

// The shell's own windows (System Settings): never listed, since signalling
// them would kill the shell. hypr/base.lua refuses this class as well.
var SHELL_CLASS = "org.quickshell";

// How long an app gets to exit after SIGTERM before it gets SIGKILL.
var GRACE_MS = 3000;

// One row per running app: [{ appClass, key, name }], sorted by name.
// `nameOf(key, appClass)` gives the label (the desktop entry's name).
function apps(windows, nameOf) {
    var seen = {};
    var out = [];
    (windows || []).forEach(function (w) {
        if (!w.appId || w.appId === SHELL_CLASS || seen[w.appId])
            return;
        seen[w.appId] = true;
        var name = nameOf ? nameOf(w.appKey, w.appId) : "";
        out.push({ appClass: w.appId, key: w.appKey, name: name || w.appId });
    });
    out.sort(function (a, b) {
        return a.name.localeCompare(b.name) || a.appClass.localeCompare(b.appClass);
    });
    return out;
}

// The sheet's selection after the app list changes: kept while its app
// still runs, else nothing.
function keepSelection(rows, appClass) {
    return rows.some(function (r) { return r.appClass === appClass; }) ? appClass : "";
}

// Apps sent SIGTERM: `pending` maps appClass -> time (ms) of the SIGTERM.
// Returns { kill: classes to SIGKILL now, pending: what is still waiting }.
// An app with no windows left has quit and is dropped; one still there
// after GRACE_MS is killed and dropped.
function escalate(pending, windows, now) {
    var running = {};
    (windows || []).forEach(function (w) { running[w.appId] = true; });
    var kill = [];
    var rest = {};
    Object.keys(pending || {}).forEach(function (cls) {
        if (!running[cls])
            return;
        if (now - pending[cls] >= GRACE_MS)
            kill.push(cls);
        else
            rest[cls] = pending[cls];
    });
    return { kill: kill, pending: rest };
}

// The confirmation question, as macOS words it.
function confirmTitle(name) {
    return "Do you want to force “" + name + "” to quit?";
}
