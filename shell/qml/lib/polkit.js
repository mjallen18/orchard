.pragma library

// The administrator password sheet (auth/AdminPrompt.qml): the shell's
// polkit agent (Quickshell.Services.Polkit). Pure helpers for wording the
// request and the PAM conversation. Passwords never pass through here.

// The sheet's bold heading: polkit's message for the action ("Authentication
// is required to …"), or a generic one.
function heading(message) {
    var m = String(message || "").trim();
    return m !== "" ? m : "An app wants to make changes.";
}

// A PAM prompt ("Password: ", "Password for alice:") -> the field's
// placeholder.
function placeholder(prompt) {
    var p = String(prompt || "").trim().replace(/[:\s]+$/, "");
    if (p === "" || /^password( for .*)?$/i.test(p))
        return "Password";
    return p;
}

// What a PAM info message asks for: "touch" (pam_u2f's cue: Touch ID as a
// FIDO key, a YubiKey), "finger" (pam_fprintd) or "" (anything else).
function infoKind(message) {
    var m = String(message || "");
    if (/touch (the|your) (device|security key|key|yubikey)|security key|fido|u2f|yubikey/i.test(m))
        return "touch";
    if (/finger|fingerprint|swipe|place your/i.test(m))
        return "finger";
    return "";
}

// The line under the heading while no password is asked for yet: the PAM
// stack tries a key or a finger first.
function waitingText(message) {
    switch (infoKind(message)) {
    case "touch":
        return "Use Touch ID or touch your security key.";
    case "finger":
        return "Place your finger on the fingerprint reader.";
    }
    var m = String(message || "").trim();
    return m !== "" ? m : "";
}

// The red line: PAM's own error, else ours after a wrong password.
function errorText(supplementary, isError, failures) {
    if (isError && String(supplementary || "").trim() !== "")
        return String(supplementary).trim();
    return failures > 0 ? "Incorrect password. Try again." : "";
}

// "Matt (matt)", or the group: polkit may offer any admin account.
function identityLabel(identity) {
    if (!identity)
        return "";
    var name = String(identity.string || "").replace(/^unix-(user|group):/, "");
    // displayName is the GECOS field: "Full Name,room,phone,...".
    var shown = String(identity.displayName || "").split(",")[0].trim();
    if (identity.isGroup)
        return "Group " + (shown || name);
    if (shown === "" || shown === name)
        return name;
    return name !== "" ? shown + " (" + name + ")" : shown;
}

// The next identity to offer after `current` (cycling).
function nextIdentity(identities, current) {
    var list = identities || [];
    if (list.length === 0)
        return null;
    var i = list.indexOf(current);
    return list[(i + 1) % list.length];
}
