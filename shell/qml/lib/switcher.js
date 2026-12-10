.pragma library
.import "dock.js" as D

// Pure logic for the Cmd+Tab app switcher: app order and the key state
// machine. No QML types, so it is unit-tested.

function parkedWs(ws) {
    return ws === "special:minimized" || ws === "special:hidden";
}

// One entry per appKey, most recently used first (lowest focusHistoryId among
// its windows). `address` is the most recent non-parked window, or the most
// recent parked one when the app has none; `parked` when every window of the
// app is minimized/hidden. The app owning `focusedAddress`
// goes first regardless of focusHistoryId; an unknown address changes nothing.
function order(windows, focusedAddress) {
    var apps = {}, keys = [];
    (windows || []).forEach(function (w) {
        var rec = apps[w.appKey];
        if (!rec) {
            rec = apps[w.appKey] = { key: w.appKey, address: null, best: w.focusHistoryId, parked: true,
                                     liveBest: Infinity, parkedBest: Infinity, parkedAddr: null };
            keys.push(w.appKey);
        }
        if (w.focusHistoryId < rec.best)
            rec.best = w.focusHistoryId;
        if (parkedWs(w.workspace)) {
            if (w.focusHistoryId < rec.parkedBest) {
                rec.parkedBest = w.focusHistoryId;
                rec.parkedAddr = w.address;
            }
        } else {
            rec.parked = false;
            if (w.focusHistoryId < rec.liveBest) {
                rec.liveBest = w.focusHistoryId;
                rec.address = w.address;
            }
        }
    });
    keys.forEach(function (k) {
        if (apps[k].address === null)
            apps[k].address = apps[k].parkedAddr;
    });
    var out = keys.map(function (k) { return apps[k]; });
    // Stable on ties: Array.sort isn't guaranteed stable everywhere.
    out = out.map(function (e, i) { return { e: e, i: i }; })
        .sort(function (x, y) { return (x.e.best - y.e.best) || (x.i - y.i); })
        .map(function (x) { return { key: x.e.key, address: x.e.address, parked: x.e.parked }; });
    var f = (windows || []).filter(function (w) { return w.address === focusedAddress; })[0];
    if (f) {
        var at = -1;
        out.forEach(function (e, i) { if (e.key === f.appKey) at = i; });
        if (at > 0)
            out.unshift(out.splice(at, 1)[0]);
    }
    return out;
}

function initial() {
    return { phase: "idle", index: 0 };
}

function wrap(i, count) {
    return ((i % count) + count) % count;
}

// Key state machine. `event`: next|prev|release|esc|timeout|focusLost|
// showTimer. Returns {state, action, index}: action is null|"show"|"commit"|
// "cancel" and `index` the selection it applies to; after commit/cancel the
// state is initial(). count == 0 never leaves idle.
function step(state, event, count) {
    var s = { phase: state.phase, index: state.index };
    if (!(count > 0))
        return { state: initial(), action: null, index: 0 };
    if (s.phase === "idle") {
        if (event === "next" || event === "prev") {
            s.phase = "pending";
            s.index = event === "next" ? (count < 2 ? 0 : 1) : wrap(-1, count);
        }
        return { state: s, action: null, index: s.index };
    }
    if (event === "next" || event === "prev") {
        s.index = wrap(s.index + (event === "next" ? 1 : -1), count);
        return { state: s, action: null, index: s.index };
    }
    if (event === "showTimer") {
        if (s.phase === "pending")
            s.phase = "shown";
        return { state: s, action: s.phase === "shown" && state.phase === "pending" ? "show" : null, index: s.index };
    }
    if (event === "release" || event === "timeout" || event === "focusLost")
        return { state: initial(), action: "commit", index: s.index };
    if (event === "esc")
        return { state: initial(), action: "cancel", index: s.index };
    return { state: s, action: null, index: s.index };
}

// Lua to bring the chosen app forward (`windows` = all windows). Visible
// entry: focus only. Any window on special:hidden: restore every hidden
// window of the app to workspaceId (Cmd+H semantics, as the Dock does).
// Minimized only: restore just entry.address. A null workspaceId restores
// nothing.
function commitLua(entry, workspaceId, windows) {
    if (!entry)
        return "";
    var parts = [];
    if (entry.parked && workspaceId !== null && workspaceId !== undefined) {
        var hidden = (windows || []).filter(function (w) {
            return w.appKey === entry.key && w.workspace === "special:hidden";
        });
        if (hidden.length)
            parts = hidden.map(function (w) { return D.restoreLua(w.address, workspaceId); });
        else
            parts.push(D.restoreLua(entry.address, workspaceId));
    }
    parts.push(D.focusLua(entry.address));
    return parts.filter(function (p) { return p !== ""; }).join(" ");
}
