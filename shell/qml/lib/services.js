.pragma library

// Pure parsers for the Control Centre's external-tool state.

// brightnessctl arguments picking a device: a named one, or with no name the
// first device of the backlight class (whatever the laptop's panel is called).
function brightnessSelector(device) {
    return device ? ["-d", device] : ["-c", "backlight"];
}

// `brightnessctl -m -d <dev> info` prints one CSV line:
//   apple-panel-bl,backlight,250,49%,500   (name,class,current,percent,max)
// -> {name, value: 0..1, max} or null when the device is missing / output unusable.
// `value` is on brightnessctl's -e<exponent> curve (current/max)^(1/exponent),
// so a slider and `brightnessctl -e<exponent> set N%` agree; default linear.
function parseBrightness(text, exponent) {
    if (!text)
        return null;
    var f = String(text).split("\n")[0].trim().split(",");
    if (f.length < 5)
        return null;
    var cur = Number(f[2]);
    var max = Number(f[4]);
    if (!(isFinite(cur) && isFinite(max)) || max <= 0 || f[2].trim() === "")
        return null;
    var e = exponent > 0 ? exponent : 1;
    return {name: f[0].trim(), value: Math.pow(Math.max(0, Math.min(1, cur / max)), 1 / e), max: max};
}

// 0..1 -> integer percent for `brightnessctl set N%`, never below minPercent
// (the display must not be set fully dark from a slider).
function brightnessPercent(v, minPercent) {
    var p = Math.round(Math.max(0, Math.min(1, v)) * 100);
    return Math.max(minPercent, p);
}

// playing: bool[] in Mpris registration order -> index of the player to show:
// the first playing one, else the most recent (last); -1 when there are none.
function pickPlayer(playing) {
    if (!playing || playing.length === 0)
        return -1;
    for (var i = 0; i < playing.length; i++) {
        if (playing[i])
            return i;
    }
    return playing.length - 1;
}
