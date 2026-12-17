.pragma library

// PIN and passphrase prompts from orchard-pinentry (helpers/pinentry), the
// pinentry gpg-agent and yubikey-agent run. Pure helpers for
// services/Pinentry.qml and pinentry/PinPrompt.qml. PINs pass through
// answerLine; nothing in this file logs them.

var KINDS = ["pin", "confirm", "message"];
var FIELDS = ["title", "desc", "prompt", "error", "ok", "cancel", "notok", "repeat", "repeaterror"];
// Longest text kept from the agent (a description is a few lines).
var MAX_TEXT = 2000;

function str(v) {
    return typeof v === "string" ? v.slice(0, MAX_TEXT) : "";
}

// One line from orchard-pinentry -> a checked request, or null.
function parse(line) {
    var d = null;
    try {
        d = JSON.parse(line);
    } catch (e) {
        return null;
    }
    if (!d || typeof d !== "object" || Array.isArray(d) || KINDS.indexOf(d.kind) < 0)
        return null;
    var r = { kind: d.kind };
    for (var i = 0; i < FIELDS.length; i++)
        r[FIELDS[i]] = str(d[FIELDS[i]]);
    return r;
}

// The reply line. A refusal never carries what was typed.
function answerLine(ok, value, notok) {
    var a = { ok: ok === true };
    if (a.ok && typeof value === "string" && value !== "")
        a.value = value;
    if (!a.ok && notok === true)
        a.notok = true;
    return JSON.stringify(a) + "\n";
}

// A button label without its mnemonic marks ("_OK" -> "OK", "a__b" -> "a_b").
function label(text, fallback) {
    var t = String(text || "").replace(/__/g, "\u0000").replace(/_/g, "").replace(/\u0000/g, "_").trim();
    return t !== "" ? t : fallback;
}

// A YubiKey, smart card or security key prompt (gpg-agent's card PINs,
// yubikey-agent's PIV PIN), as opposed to a key passphrase.
function isSecurityKey(req) {
    var all = [req.title, req.desc, req.prompt].join("\n");
    return /yubikey|smart ?card|security key|unlock the card|\bcard\b|\b(admin |reset )?pin\b/i.test(all);
}

function lines(text) {
    return String(text || "").replace(/\r/g, "").split("\n");
}

// A title that only names the program asking ("yubikey-agent PIN Prompt").
function genericTitle(title) {
    return /pin prompt$/i.test(title);
}

// The dialog's bold heading and body. gpg-agent sets no title and puts a
// sentence first in the description ("Please unlock the card"); that line
// becomes the heading. yubikey-agent's title is its program name and its
// description the key's serial number: that gets a heading of our own.
function heading(req) {
    var title = String(req.title || "").trim();
    if (title !== "" && !genericTitle(title))
        return title;
    if (title !== "" && req.kind === "pin")
        return /yubikey/i.test(req.desc + title) ? "Enter your YubiKey PIN" : "Enter the PIN for your security key";
    var first = lines(req.desc).map(s => s.trim()).find(s => s !== "");
    if (first)
        return first;
    if (req.kind === "pin")
        return isSecurityKey(req) ? "Enter the PIN for your security key" : "Enter passphrase";
    return title !== "" ? title : "Confirm";
}

function body(req) {
    var title = String(req.title || "").trim();
    var ls = lines(req.desc);
    if (title === "" || (genericTitle(title) && req.kind !== "pin")) {
        // The first line is the heading.
        var i = ls.findIndex(s => s.trim() !== "");
        ls = i >= 0 ? ls.slice(i + 1) : [];
    }
    while (ls.length && ls[0].trim() === "")
        ls.shift();
    while (ls.length && ls[ls.length - 1].trim() === "")
        ls.pop();
    return ls.join("\n");
}

// The field's placeholder: "PIN", "Passphrase", without a trailing colon.
function placeholder(req) {
    var p = String(req.prompt || "").trim().replace(/[:\s]+$/, "");
    if (/^please enter your pin$/i.test(p))
        return "PIN";
    return p !== "" ? p : (isSecurityKey(req) ? "PIN" : "Passphrase");
}

// Whether OK may be pressed: a PIN prompt with a repeat field needs both
// to match. An empty PIN is the agent's to refuse.
function canSubmit(req, value, repeat) {
    if (!req || req.kind !== "pin")
        return true;
    return req.repeat === "" || value === repeat;
}

// Queue: requests with ids; the first is shown.
function enqueue(queue, req) {
    return queue.concat([req]);
}

function drop(queue, id) {
    return queue.filter(r => r.id !== id);
}
