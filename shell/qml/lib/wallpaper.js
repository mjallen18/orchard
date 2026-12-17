.pragma library

// Bing picture of the day (the same source as Plasma's Bing wallpaper
// plugin). `json` is the body of
// https://www.bing.com/HPImageArchive.aspx?format=js&idx=0&n=1 ; returns the
// UHD image URL, or null when the body is unusable.
function bingImageUrl(json) {
    var data;
    try {
        data = JSON.parse(json);
    } catch (e) {
        return null;
    }
    var img = data && data.images && data.images[0];
    var base = img && (img.urlbase || "");
    if (base)
        return "https://www.bing.com" + base + "_UHD.jpg";
    if (img && img.url)
        return "https://www.bing.com" + img.url;
    return null;
}

// The wallpaper file the shell shows: the configured one (env value, set by
// the home-manager module's `wallpaper` option) when non-empty, else the last
// Bing picture saved under stateDir. A plain path, not a URL.
function source(envValue, stateDir) {
    return envValue ? envValue : stateDir + "/wallpaper.jpg";
}

// The wallpaper setting (Preferences key "wallpaper"): "" follows the Nix
// configuration, BING is the picture of the day, anything else is an
// absolute image path.
var BING = "bing";

// What automatic brightness learned (desktop.json): the offset from manual
// adjustments (lib/autobrightness.js) and the keyboard backlight's level in
// low light. Per-field fallback; never throws.
function parseDesktopState(text) {
    var data = null;
    try {
        data = JSON.parse(text);
    } catch (e) {
        data = null;
    }
    var off = data && typeof data.brightnessOffset === "number" && isFinite(data.brightnessOffset)
        ? Math.max(-0.6, Math.min(0.6, data.brightnessOffset)) : 0;
    var kl = data && typeof data.keyboardLevel === "number" && isFinite(data.keyboardLevel)
        ? Math.max(0.05, Math.min(1, data.keyboardLevel)) : 0.5;
    return { brightnessOffset: off, keyboardLevel: kl };
}

function serializeDesktopState(state) {
    return JSON.stringify({
        brightnessOffset: Math.round((state.brightnessOffset || 0) * 1000) / 1000,
        keyboardLevel: Math.round((state.keyboardLevel > 0 ? state.keyboardLevel : 0.5) * 1000) / 1000
    }, null, 2);
}

// What the desktop shows: {bing: true} or {bing: false, path}.
function effective(choice, envValue) {
    if (choice === BING)
        return { bing: true, path: "" };
    if (choice && choice.charAt(0) === "/")
        return { bing: false, path: choice };
    if (envValue)
        return { bing: false, path: envValue };
    return { bing: true, path: "" };
}

// The file the lock screen shows: the chosen or configured picture, else the
// last picture of the day the desktop saved under stateDir.
function lockSource(choice, envValue, stateDir) {
    var e = effective(choice, envValue);
    return e.bing ? stateDir + "/wallpaper.jpg" : e.path;
}

// Image files for the picker, from FolderListModel-style names; hidden files
// and non-images are dropped.
function isImage(name) {
    return /^[^.].*\.(jpe?g|png|webp)$/i.test(String(name || ""));
}

// Mean relative luminance (0..1, Rec. 709 weights on sRGB values) of RGBA
// bytes, e.g. Canvas getImageData().data. Fully transparent pixels are
// skipped; returns -1 when nothing is left to measure.
function meanLuminance(rgba) {
    var sum = 0;
    var n = 0;
    for (var i = 0; i + 3 < rgba.length; i += 4) {
        if (rgba[i + 3] === 0)
            continue;
        sum += (0.2126 * rgba[i] + 0.7152 * rgba[i + 1] + 0.0722 * rgba[i + 2]) / 255;
        n++;
    }
    return n === 0 ? -1 : sum / n;
}

// Whether the bar should switch to dark text, as macOS does over a bright
// wallpaper. -1 (unmeasured) keeps the light default.
function barTextDark(luminance) {
    return luminance > 0.6;
}

// How busy a w-pixel-wide RGBA strip is: the mean luminance step (0..1)
// between each pixel and its right and lower neighbours. Fine texture such
// as snowy treetops scores high even when the mean brightness is ordinary.
// Returns -1 for an empty strip. Depends on the sampling width, so callers
// measure at a fixed one (Tokens.wallpaperProbeWidth).
function edgeContrast(rgba, w) {
    var h = w > 0 ? Math.floor(rgba.length / 4 / w) : 0;
    if (h === 0)
        return -1;
    function lum(i) {
        return (0.2126 * rgba[i] + 0.7152 * rgba[i + 1] + 0.0722 * rgba[i + 2]) / 255;
    }
    var sum = 0;
    var n = 0;
    for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
            var i = (y * w + x) * 4;
            var l = lum(i);
            if (x + 1 < w) {
                sum += Math.abs(lum(i + 4) - l);
                n++;
            }
            if (y + 1 < h) {
                sum += Math.abs(lum(i + w * 4) - l);
                n++;
            }
        }
    }
    return n === 0 ? -1 : sum / n;
}

// Whether the clear bar needs a blurred backdrop to keep its text readable:
// the wallpaper under it is too busy (edgeContrast at an 864 px wide sample).
// Calibrated on Bing's 2026-12-17 snowy forest (0.060) against ordinary
// photos (0.007..0.038). -1 (unmeasured) keeps the bar clear.
function barNeedsBackdrop(edge) {
    return edge > 0.045;
}

// The part of an iw x ih image that a PreserveAspectCrop fill of a w x h
// window shows in its top `barH` rows: {x, y, w, h} in image pixels.
function barStrip(iw, ih, w, h, barH) {
    var scale = Math.max(w / iw, h / ih);
    var vw = w / scale;
    var vh = h / scale;
    return { x: (iw - vw) / 2, y: (ih - vh) / 2, w: vw, h: barH / scale };
}

// Same crop, bottom `stripH` rows (the Dock's strip): {x, y, w, h} in image pixels.
function bottomStrip(iw, ih, w, h, stripH) {
    var r = barStrip(iw, ih, w, h, stripH);
    var vh = h * r.h / stripH;
    r.y = r.y + vh - r.h;
    return r;
}

// Right-click menu of the desktop (bar/DesktopMenu.qml), as on macOS.
function desktopMenuModel() {
    return [
        { label: "Change Wallpaper…", action: "wallpaper", separator: false },
        { label: "", action: null, separator: true },
        { label: "Open Desktop Folder", action: "desktop-folder", separator: false }
    ];
}

// Top-left corner for a w x h menu opened at the pointer (x, y) on a
// screenW x screenH screen: to the right of and below the pointer, flipped
// to the left / above where it would run off the screen, never off its
// top-left edge.
function menuOrigin(x, y, w, h, screenW, screenH) {
    var ox = x + w > screenW ? x - w : x;
    var oy = y + h > screenH ? y - h : y;
    return { x: Math.max(0, Math.round(ox)), y: Math.max(0, Math.round(oy)) };
}
