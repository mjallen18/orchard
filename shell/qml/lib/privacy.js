.pragma library

// The menu bar's privacy dots: which capture devices apps are using. No QML
// types, so it is unit-tested; services/Privacy.qml feeds it PipeWire's
// links as plain objects.

// Video sources the screen-cast portals create (xdg-desktop-portal-hyprland
// "xdph-streaming-…", -wlr "xdpw-stream-…"); every other video source is a
// camera.
var SCREEN_SOURCE = /^xdp[hw]/;

// links: [{ source: "audio-source" | "video-source" | "other", sourceName,
// targetIsStream }], one per connected source/target pair. A link exists
// while an app holds the device open (as macOS shows it, muted or not).
// Returns { mic, camera, screen }.
function inUse(links) {
    var a = apps(links);
    return { mic: a.mic !== null, camera: a.camera !== null, screen: a.screen !== null };
}

// Which device a link captures: "mic", "camera", "screen" or "" (not capture).
function kind(l) {
    if (l.source === "audio-source" && l.targetIsStream)
        return "mic";
    if (l.source === "video-source")
        return SCREEN_SOURCE.test(l.sourceName || "") ? "screen" : "camera";
    return "";
}

// The apps behind each device: { mic, camera, screen }, each null while the
// device is idle, else the sorted unique names of the apps holding it (from
// each link's targetName; empty names are skipped, so the list may be empty
// while the device is in use).
function apps(links) {
    var r = { mic: null, camera: null, screen: null };
    (links || []).forEach(function (l) {
        var k = kind(l);
        if (k === "")
            return;
        if (r[k] === null)
            r[k] = [];
        if (l.targetName && r[k].indexOf(l.targetName) < 0)
            r[k].push(l.targetName);
    });
    ["mic", "camera", "screen"].forEach(function (k) {
        if (r[k] !== null)
            r[k].sort();
    });
    return r;
}

// Tooltip text: one line per active device, e.g. "Microphone: Discord, Firefox".
function summary(a) {
    var labels = { mic: "Microphone", camera: "Camera", screen: "Screen recording" };
    var lines = [];
    ["mic", "camera", "screen"].forEach(function (k) {
        if (a[k] === null)
            return;
        lines.push(labels[k] + (a[k].length ? ": " + a[k].join(", ") : ""));
    });
    return lines.join("\n");
}
