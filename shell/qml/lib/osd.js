.pragma library
.import "icons.js" as I

// The volume / brightness overlay (macOS 27 shows these as a Control Centre
// style module under the menu bar). Pure kind -> card mapping, unit-tested.

var KINDS = ["volume", "display", "keyboard"];

function isKind(kind) {
    return KINDS.indexOf(kind) >= 0;
}

// -> {title, icon, iconMax, value 0..1} for one kind, or null for an
// unknown kind. A muted sink shows an empty track with the muted speaker.
function card(kind, volume, muted, display, keyboard) {
    var clamp = function (v) {
        var n = Number(v);
        return isFinite(n) ? Math.max(0, Math.min(1, n)) : 0;
    };
    if (kind === "volume")
        return { title: "Sound", icon: I.volumeIcon(clamp(volume), muted === true),
                 iconMax: "speaker-3", value: muted === true ? 0 : clamp(volume) };
    if (kind === "display")
        return { title: "Display", icon: "sun", iconMax: "sun", value: clamp(display) };
    if (kind === "keyboard")
        return { title: "Keyboard Brightness", icon: "keyboard-brightness",
                 iconMax: "keyboard-brightness", value: clamp(keyboard) };
    return null;
}
