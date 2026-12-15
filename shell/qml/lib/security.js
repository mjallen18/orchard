.pragma library

// System Settings > Privacy & Security: what apps may use (the portal
// permission store), and a few read-only facts about this machine's
// security (disk encryption, firewall, fingerprint, screen lock). argv
// builders and parsers; pure.

var DASH = "—";

// The portal permission store's tables and the ids Orchard lists, with the
// macOS name for each. Apps appear once a portal asked them (sandboxed
// apps), and Remove forgets the answer so the portal asks again.
var CATEGORIES = [
    { table: "devices", id: "camera", label: "Camera" },
    { table: "devices", id: "microphone", label: "Microphone" },
    { table: "devices", id: "speakers", label: "Speakers" },
    { table: "location", id: "location", label: "Location Services" },
    { table: "screenshot", id: "screenshot", label: "Screen Capture" },
    { table: "background", id: "background", label: "Background Activity" }
];

var STORE = ["--user", "--json=short", "call", "org.freedesktop.impl.portal.PermissionStore",
             "/org/freedesktop/impl/portal/PermissionStore", "org.freedesktop.impl.portal.PermissionStore"];

// App ids and table/ids are DNS-style names; anything else is refused.
function validName(s) {
    return typeof s === "string" && /^[A-Za-z0-9._-]+$/.test(s);
}

// One shell loop prints "## table id" and the Lookup's JSON for each
// category; a category nobody has an entry for fails quietly.
function permissionsArgs() {
    var pairs = CATEGORIES.map(function (c) { return c.table + ":" + c.id; }).join(" ");
    var script = "for p in " + pairs + "; do t=${p%%:*}; i=${p#*:}; echo \"## $t $i\"; "
        + "busctl " + STORE.join(" ") + " Lookup ss \"$t\" \"$i\" 2>/dev/null; echo; done";
    return ["sh", "-c", script];
}

function removeArgs(table, id, app) {
    if (!validName(table) || !validName(id) || !validName(app))
        return [];
    return ["busctl"].concat(STORE, ["DeletePermission", "sss", table, id, app]);
}

// The permissions script's output -> [{table, id, label, apps: [{app, grant}]}],
// in CATEGORIES order, with every category present (apps may be empty).
// grant is the first permission string ("yes", "no", "ask"), or "".
function parsePermissions(text) {
    var found = {};
    String(text || "").split(/^## /m).forEach(function (chunk) {
        var nl = chunk.indexOf("\n");
        if (nl < 0)
            return;
        var key = chunk.slice(0, nl).trim().replace(" ", ":");
        var json = chunk.slice(nl + 1).trim();
        if (json === "")
            return;
        var perms = null;
        try {
            var r = JSON.parse(json);
            perms = r && r.data && r.data[0] && typeof r.data[0] === "object" ? r.data[0] : null;
        } catch (e) {
            perms = null;
        }
        if (!perms)
            return;
        found[key] = Object.keys(perms).sort().filter(validName).map(function (app) {
            var v = perms[app];
            return { app: app, grant: Array.isArray(v) && v.length > 0 ? String(v[0]) : "" };
        });
    });
    return CATEGORIES.map(function (c) {
        return { table: c.table, id: c.id, label: c.label, apps: found[c.table + ":" + c.id] || [] };
    });
}

function grantLabel(grant) {
    return grant === "yes" ? "Allowed" : grant === "no" ? "Not allowed" : grant === "ask" ? "Asks each time" : "Set";
}

// Active-now row: "In use by A, B" / "In use" / "Not in use".
function inUse(names) {
    if (names === null || names === undefined)
        return "Not in use";
    return names.length > 0 ? "In use by " + names.join(", ") : "In use";
}

// ---- Security facts --------------------------------------------------

function encryptionArgs() {
    return ["lsblk", "-rno", "NAME,TYPE"];
}

// `lsblk -rno NAME,TYPE` -> the names of dm-crypt mappings (LUKS).
function parseEncryption(text) {
    var out = [];
    String(text || "").split("\n").forEach(function (line) {
        var m = /^(\S+)\s+crypt\s*$/.exec(line);
        if (m && out.indexOf(m[1]) < 0)
            out.push(m[1]);
    });
    return out;
}

function encryptionLabel(names) {
    return names.length > 0 ? "On · " + names.join(", ") : "Off";
}

// NixOS runs its firewall as firewall.service.
function firewallArgs() {
    return ["systemctl", "show", "firewall.service", "-p", "LoadState", "-p", "ActiveState"];
}

// -> "active" | "inactive" | "none" (no firewall unit on this system).
function parseFirewall(text) {
    var kv = {};
    String(text || "").split("\n").forEach(function (line) {
        var i = line.indexOf("=");
        if (i > 0)
            kv[line.slice(0, i)] = line.slice(i + 1).trim();
    });
    if (kv.LoadState !== "loaded")
        return "none";
    return kv.ActiveState === "active" ? "active" : "inactive";
}

function firewallLabel(state) {
    return state === "active" ? "On" : state === "inactive" ? "Off" : "Not configured";
}

// User names are login names.
function validUser(name) {
    return typeof name === "string" && /^[a-z_][a-z0-9_.-]*\$?$/i.test(name);
}

function fingerprintArgs(user) {
    return validUser(user) ? ["fprintd-list", user] : [];
}

// `fprintd-list user` -> {sensor: bool, fingers: ["right-index-finger", …]}.
function parseFingerprints(text) {
    var t = String(text || "");
    var fingers = [];
    t.split("\n").forEach(function (line) {
        var m = /^\s*-\s*#\d+:\s*(\S+)/.exec(line);
        if (m)
            fingers.push(m[1]);
    });
    return { sensor: /found [1-9]\d* devices?/i.test(t) || /Fingerprints for user/i.test(t), fingers: fingers };
}

// "right-index-finger" -> "Right index finger".
function fingerName(f) {
    var s = String(f || "").replace(/-/g, " ");
    return s.charAt(0).toUpperCase() + s.slice(1);
}

function fingerprintLabel(fp) {
    if (!fp || !fp.sensor)
        return "No fingerprint sensor";
    if (fp.fingers.length === 0)
        return "No fingerprints enrolled";
    return fp.fingers.length === 1 ? fingerName(fp.fingers[0]) : fp.fingers.length + " fingerprints";
}

// Seconds idle before the screen locks (idle.lockAfter; 0 = never).
function lockLabel(seconds) {
    var s = Number(seconds);
    if (!(s > 0))
        return "Never";
    if (s < 60)
        return "After " + s + " seconds of inactivity";
    var m = Math.round(s / 60);
    return "After " + m + (m === 1 ? " minute" : " minutes") + " of inactivity";
}
