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
