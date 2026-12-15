.pragma library

// Clipboard history for Spotlight: parsing `cliphist list`, filtering, and the
// commands. Pure. Typing "clip" or "clipboard" followed by a space (or just
// "clipboard") in Spotlight switches it to the history.

var MAX_SHOWN = 8;

// The filter text when `text` asks for the history, else null.
function trigger(text) {
    var m = /^(clip|clipboard)(\s+(.*))?$/i.exec(String(text === undefined || text === null ? "" : text));
    if (!m)
        return null;
    if (m[2] === undefined && m[1].toLowerCase() === "clip")
        return null;
    return (m[3] || "").trim();
}

// `cliphist list` stdout: "<id>\t<preview>" per line, newest first. Binary
// entries read "[[ binary data 12 KiB png 100x100 ]]".
function parseList(stdout) {
    var out = [];
    String(stdout || "").split("\n").forEach(function (line) {
        var m = /^(\d+)\t(.*)$/.exec(line);
        if (!m)
            return;
        var bin = /^\[\[ binary data /.test(m[2]);
        out.push({ id: m[1], preview: m[2].trim(), binary: bin });
    });
    return out;
}

// Entries whose preview contains every word of `filter` (case-insensitive).
function filter(entries, filterText, limit) {
    var words = String(filterText || "").toLowerCase().split(/\s+/).filter(function (w) { return w !== ""; });
    var out = (entries || []).filter(function (e) {
        var p = e.preview.toLowerCase();
        return words.every(function (w) { return p.indexOf(w) >= 0; });
    });
    return out.slice(0, limit === undefined ? MAX_SHOWN : limit);
}

// Result items for lib/spotlight.js sections().
function items(entries) {
    return (entries || []).map(function (e) {
        return { id: "clip:" + e.id, kind: "clip",
                 label: e.binary ? e.preview.replace(/^\[\[ binary data /, "").replace(/ \]\]$/, "") : e.preview,
                 detail: e.binary ? "Image" : "Text", icon: "", payload: e.id };
    });
}

// Put entry `id` (digits only) back on the clipboard.
function copyArgv(id) {
    if (!/^\d+$/.test(String(id)))
        return [];
    return ["sh", "-c", "cliphist decode \"$1\" | wl-copy", "sh", String(id)];
}

// The two watchers: text and images, each storing every change.
function watchArgvs() {
    return [["wl-paste", "--type", "text", "--watch", "cliphist", "store"],
            ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]];
}

function listArgv() {
    return ["cliphist", "list"];
}

// What "clip" shows while the history is off: one row that opens the setting.
function offItems() {
    return [{ id: "clip-off", kind: "clipoff", label: "Clipboard history is off",
              detail: "Turn it on in Privacy & Security", icon: "", payload: "" }];
}
