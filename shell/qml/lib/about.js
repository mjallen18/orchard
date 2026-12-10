.pragma library

var DASH = "—";

function orDash(s) {
    var t = s === undefined || s === null ? "" : String(s).trim();
    return t === "" ? DASH : t;
}

// Device-tree strings are NUL-terminated; FileView hands the NUL through.
function cleanModel(raw) {
    if (raw === undefined || raw === null)
        return DASH;
    return orDash(String(raw).replace(/\u0000/g, ""));
}

// `VERSION="25.11 (Xantusia)"` -> "25.11 (Xantusia)".
function osVersion(osRelease) {
    if (!osRelease)
        return DASH;
    var m = /^VERSION=(.*)$/m.exec(osRelease);
    if (!m)
        return DASH;
    return orDash(m[1].replace(/^["']|["']$/g, ""));
}

// `MemTotal:       16384000 kB` -> "16 GB" (GiB, rounded like macOS).
function memTotal(meminfo) {
    if (!meminfo)
        return DASH;
    var m = /^MemTotal:\s*(\d+)\s*kB/m.exec(meminfo);
    if (!m)
        return DASH;
    var gb = Math.round(parseInt(m[1], 10) / 1048576);
    return (gb < 1 ? 1 : gb) + " GB";
}

// "Apple MacBook Pro (16-inch, M2 Pro, 2023)" -> { name: "MacBook Pro",
// detail: "16-inch, M2 Pro, 2023" }, as About This Mac shows it. A model
// without a parenthesised part is all name; a missing one is DASH.
function splitModel(model) {
    var t = cleanModel(model);
    var m = /^(.*?)\s*\(([^()]*)\)\s*$/.exec(t);
    var name = m ? m[1] : t;
    var detail = m ? m[2].trim() : "";
    name = name.replace(/^Apple\s+/, "").trim();
    return { name: name === "" ? DASH : name, detail: detail };
}
