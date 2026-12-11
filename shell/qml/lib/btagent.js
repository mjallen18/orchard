.pragma library

// The BlueZ pairing agent (orchard-bt-agent, helpers/bt-agent): its line
// protocol and the sheets System Settings > Bluetooth shows for it. Pure
// helpers for services/BluetoothAgent.qml. PINs and passkeys pass through
// here; nothing in this file logs them.

var ANSWERED = ["confirm", "authorize", "pin", "passkey"];
var DISPLAYED = ["display-pin", "display-passkey"];

function needsAnswer(kind) {
    return ANSWERED.indexOf(kind) >= 0;
}

function isDisplay(kind) {
    return DISPLAYED.indexOf(kind) >= 0;
}

function isInt(v) {
    return typeof v === "number" && isFinite(v) && Math.floor(v) === v;
}

// One line from the helper -> a checked message, or null:
//   {type: "ready"} | {type: "error", message} | {type: "cancel", ids}
//   {type: "request", id, kind, device, address, passkey, pin, entered}
function parse(line) {
    var d = null;
    try {
        d = JSON.parse(line);
    } catch (e) {
        return null;
    }
    if (!d || typeof d !== "object" || Array.isArray(d))
        return null;
    switch (d.type) {
    case "ready":
        return { type: "ready" };
    case "error":
        return { type: "error", message: String(d.message || "") };
    case "cancel":
        return { type: "cancel", ids: Array.isArray(d.ids) ? d.ids.filter(isInt) : [] };
    case "request":
        if (!isInt(d.id) || (!needsAnswer(d.kind) && !isDisplay(d.kind)) || typeof d.device !== "string")
            return null;
        var passkey = typeof d.passkey === "string" && /^\d{6}$/.test(d.passkey) ? d.passkey : "";
        if ((d.kind === "confirm" || d.kind === "display-passkey") && passkey === "")
            return null;
        var pin = typeof d.pin === "string" ? d.pin : "";
        if (d.kind === "display-pin" && pin === "")
            return null;
        return {
            type: "request",
            id: d.id,
            kind: d.kind,
            device: d.device,
            address: typeof d.address === "string" ? d.address : "",
            passkey: passkey,
            pin: pin,
            entered: isInt(d.entered) ? Math.max(0, Math.min(6, d.entered)) : 0,
            at: 0
        };
    default:
        return null;
    }
}

// The reply line for request `id`; `value` only for pin/passkey.
function answerLine(id, ok, value) {
    var o = { id: id, ok: ok === true };
    if (ok === true && typeof value === "string" && value !== "")
        o.value = value;
    return JSON.stringify(o) + "\n";
}

// A legacy PIN: 1 to 16 printable characters.
function validPin(s) {
    return typeof s === "string" && s.length >= 1 && s.length <= 16 && /^[\x20-\x7e]+$/.test(s);
}

// A passkey as typed: 1 to 6 digits (0..999999).
function validPasskey(s) {
    return typeof s === "string" && /^\d{1,6}$/.test(s);
}

// Add a request to the queue. A display request for a device that already
// has one of the same kind replaces it in place (DisplayPasskey repeats as
// digits are typed on the device).
function enqueue(queue, req) {
    var q = (queue || []).slice();
    if (isDisplay(req.kind)) {
        for (var i = 0; i < q.length; i++) {
            if (q[i].kind === req.kind && q[i].device === req.device) {
                q[i] = req;
                return q;
            }
        }
    }
    q.push(req);
    return q;
}

function dropIds(queue, ids) {
    return (queue || []).filter(function (r) {
        return (ids || []).indexOf(r.id) < 0;
    });
}

function dropFirst(queue) {
    return (queue || []).slice(1);
}

// Display requests end when the device's pairing does: `done(device)` says
// whether the device at that D-Bus path is no longer pairing.
function dropFinished(queue, done) {
    return (queue || []).filter(function (r) {
        return !isDisplay(r.kind) || !done(r.device);
    });
}

// "123456" -> "123 456", as macOS shows pairing codes.
function spaced(code) {
    var s = String(code || "");
    return s.length === 6 ? s.slice(0, 3) + " " + s.slice(3) : s;
}

// The sheet for a request: {title, message, code, field ("" | "pin" |
// "passkey"), confirm (button label; "" = none), cancel (button label)}.
// `name` is the device's name (or its address).
function sheet(req, name) {
    var n = "“" + (name || (req && req.address) || "Bluetooth device") + "”";
    switch (req ? req.kind : "") {
    case "confirm":
        return {
            title: "Pair with " + n + "?",
            message: "Make sure " + n + " shows this code.",
            code: spaced(req.passkey), field: "", confirm: "Pair", cancel: "Cancel"
        };
    case "authorize":
        return {
            title: "Pairing request from " + n,
            message: "Allow " + n + " to pair with this computer?",
            code: "", field: "", confirm: "Pair", cancel: "Decline"
        };
    case "pin":
        return {
            title: "Enter the PIN for " + n,
            message: "Enter the PIN the device's manual gives. Devices without a keypad often use 0000 or 1234.",
            code: "", field: "pin", confirm: "Pair", cancel: "Cancel"
        };
    case "passkey":
        return {
            title: "Enter the code shown on " + n,
            message: "Type the 6-digit code " + n + " shows.",
            code: "", field: "passkey", confirm: "Pair", cancel: "Cancel"
        };
    case "display-pin":
        return {
            title: "Pair with " + n,
            message: "Type this PIN on " + n + ", then press Return.",
            code: req.pin, field: "", confirm: "", cancel: "Cancel"
        };
    case "display-passkey":
        return {
            title: "Pair with " + n,
            message: "Type this code on " + n + ", then press Return."
                + (req.entered > 0 ? " " + req.entered + " of 6 digits typed." : ""),
            code: spaced(req.passkey), field: "", confirm: "", cancel: "Cancel"
        };
    default:
        return { title: "", message: "", code: "", field: "", confirm: "", cancel: "Cancel" };
    }
}

// Seconds to wait before starting the helper again after it exited `fails`
// times in a row: 2, 4, 8 … up to 5 minutes (a missing helper stays quiet).
function respawnDelay(fails) {
    return Math.min(300, Math.pow(2, Math.max(1, fails))) * 1000;
}
