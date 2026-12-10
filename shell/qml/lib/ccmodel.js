.pragma library

// Pure Control Centre tile state; the panel binds to these.

// dev: {enabled, hardwareEnabled, connectedName: string|null}, or null when
// there is no Wi-Fi device.
function wifiTile(dev) {
    if (!dev || !dev.hardwareEnabled)
        return {on: false, enabled: false, subtitle: "Unavailable"};
    if (!dev.enabled)
        return {on: false, enabled: true, subtitle: "Off"};
    return {on: true, enabled: true, subtitle: dev.connectedName ? dev.connectedName : "Not Connected"};
}

// adapter: {present, enabled, connected: string[]}, or null.
function bluetoothTile(adapter) {
    if (!adapter || !adapter.present)
        return {on: false, enabled: false, subtitle: "Unavailable"};
    if (!adapter.enabled)
        return {on: false, enabled: true, subtitle: "Off"};
    var n = adapter.connected.length;
    var sub = n === 0 ? "On" : n === 1 ? adapter.connected[0] : n + " Devices";
    return {on: true, enabled: true, subtitle: sub};
}

// nets: [{name, known, strength, ...}] -> known first, then strongest first.
// Hidden (empty-name) entries are dropped; duplicate SSIDs keep the strongest.
function sortNetworks(nets) {
    var best = {};
    for (var i = 0; i < nets.length; i++) {
        var n = nets[i];
        if (!n.name)
            continue;
        var cur = best[n.name];
        if (!cur || n.strength > cur.strength || (n.known && !cur.known))
            best[n.name] = n;
    }
    var out = Object.keys(best).map(function (k) { return best[k]; });
    out.sort(function (a, b) {
        if (a.known !== b.known)
            return a.known ? -1 : 1;
        return b.strength - a.strength;
    });
    return out;
}

function strengthBucket(s) {
    if (typeof s !== "number")
        return -1;
    return s < 0.34 ? 0 : s < 0.67 ? 1 : 2;
}

function rowKey(r) {
    return [r.name, r.known, r.connected, r.secured, strengthBucket(r.strength), r.status || ""].join("|");
}

// What a picker row shows for a connection in progress or just failed:
// `state` is "connecting" | "disconnecting" | "connected" | "disconnected";
// `pending` is a connect the user started that has not resolved yet.
// -> { status: "" | "connecting" | "disconnecting" | "failed", subtitle }
function rowStatus(state, pending, failed) {
    if (state === "connecting" || (pending && state !== "connected"))
        return { status: "connecting", subtitle: "Connecting…" };
    if (state === "disconnecting")
        return { status: "disconnecting", subtitle: "Disconnecting…" };
    if (failed && state !== "connected")
        return { status: "failed", subtitle: "Couldn't connect" };
    return { status: "", subtitle: "" };
}

// Outcome of a pending Bluetooth connect `elapsedMs` after the click:
// "done" once connected, "failed" once the device is back to disconnected
// (after a short settle, since the state only flips to connecting once the
// call is under way) or after `timeoutMs`, else "wait".
function resolvePending(connected, state, elapsedMs, settleMs, timeoutMs) {
    if (connected)
        return "done";
    if (elapsedMs >= timeoutMs)
        return "failed";
    if (state === "disconnected" && elapsedMs >= settleMs)
        return "failed";
    return "wait";
}

// Whether a picker must replace its row model. Replacing destroys every
// delegate (and any password being typed), so it is skipped when the visible
// projection is unchanged. While `frozenName` (the row with an open password
// field) is still present the model is never replaced.
function rowsNeedRebuild(oldRows, newRows, frozenName) {
    if (frozenName) {
        for (var i = 0; i < newRows.length; i++) {
            if (newRows[i].name === frozenName)
                return false;
        }
        return true;
    }
    if (oldRows.length !== newRows.length)
        return true;
    for (var j = 0; j < oldRows.length; j++) {
        if (rowKey(oldRows[j]) !== rowKey(newRows[j]))
            return true;
    }
    return false;
}

// Sorted rows -> the macOS sections: `known` (connected one first, then saved
// networks) and `other` (everything else), each keeping the incoming order.
function splitNetworks(rows) {
    var connected = [];
    var known = [];
    var other = [];
    for (var i = 0; i < rows.length; i++) {
        var r = rows[i];
        if (r.connected)
            connected.push(r);
        else if (r.known)
            known.push(r);
        else
            other.push(r);
    }
    return {known: connected.concat(known), other: other};
}

// Sound output picker. Icon for an output from its PipeWire node name and
// description: headphones / headset / display by keyword, else speakers.
function outputIcon(name, description) {
    var s = (String(name || "") + " " + String(description || "")).toLowerCase();
    if (/headset/.test(s))
        return "output-headset";
    if (/headphone|airpods|buds|earphone/.test(s))
        return "output-headphones";
    if (/hdmi|displayport|\bdp\b|monitor/.test(s))
        return "output-display";
    return "output-speakers";
}

// Sinks [{id, name, description, nickname}] and the default sink's id ->
// rows {id, label, icon, checked}, sorted by label. Label: the description
// ("Built-in Audio Speakers"), else the nickname, else the node name.
function outputRows(sinks, defaultId) {
    var out = (sinks || []).map(function (n) {
        var label = String(n.description || n.nickname || n.name || "");
        return { id: n.id, label: label, icon: outputIcon(n.name, n.description),
                 checked: defaultId !== null && defaultId !== undefined && n.id === defaultId };
    });
    out.sort(function (a, b) { return a.label < b.label ? -1 : a.label > b.label ? 1 : 0; });
    return out;
}
