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
    var r = { mic: false, camera: false, screen: false };
    (links || []).forEach(function (l) {
        if (l.source === "audio-source" && l.targetIsStream)
            r.mic = true;
        else if (l.source === "video-source") {
            if (SCREEN_SOURCE.test(l.sourceName || ""))
                r.screen = true;
            else
                r.camera = true;
        }
    });
    return r;
}
