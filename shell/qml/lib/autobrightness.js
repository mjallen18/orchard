.pragma library

// Automatic display brightness from the ambient light sensor (macOS's
// "Automatically adjust brightness"). Brightness values are 0..1 fractions.
// The curve is in log-lux, since perceived light is roughly logarithmic; the
// user's own adjustments become an offset on top of it.

var MIN = 0.01;
var OFFSET_LIMIT = 0.6;

// Brightness the curve picks for `lux`: ~4% in the dark, ~26% in a dim room
// (10 lux), ~48% indoors (100), ~70% in a bright office (1000), full in
// daylight.
function curve(lux) {
    var l = Math.log(1 + Math.max(0, lux)) / Math.LN10;
    return Math.max(0.02, Math.min(1, 0.04 + 0.22 * l));
}

function clamp(v, lo, hi) {
    return Math.max(lo, Math.min(hi, v));
}

function target(lux, offset) {
    return clamp(curve(lux) + (offset || 0), MIN, 1);
}

// The offset that makes `actual` the target at `lux` (a manual change).
function learn(actual, lux) {
    return clamp(actual - curve(lux), -OFFSET_LIMIT, OFFSET_LIMIT);
}

// Exponential smoothing in log-lux, so one shadow or a flicker doesn't move
// the display. `prev` < 0 means no history yet. Returns the new log value.
function smooth(prev, lux, alpha) {
    var l = Math.log(1 + Math.max(0, lux)) / Math.LN10;
    if (prev < 0)
        return l;
    return prev + (alpha === undefined ? 0.25 : alpha) * (l - prev);
}

function fromLog(l) {
    return Math.pow(10, l) - 1;
}

// Whether `actual` is far enough from `goal` to start moving: a little more
// than nothing in the dark, proportionally more when bright (hysteresis).
function needsChange(actual, goal) {
    return Math.abs(goal - actual) > 0.015 + 0.06 * actual;
}

// One ramp step from `cur` toward `goal`, at most `maxStep`.
function step(cur, goal, maxStep) {
    var d = goal - cur;
    if (Math.abs(d) <= maxStep)
        return goal;
    return cur + (d > 0 ? maxStep : -maxStep);
}

// Whether the backlight moved away from what we last set: someone else
// (keys, a slider) changed it. Percent rounding allows ~1%.
function changedByUser(actual, lastSet) {
    return lastSet >= 0 && Math.abs(actual - lastSet) > 0.02;
}

// One line of `monitor-sensor --light` ->
//   {sensor: true|false} for the "Has / No ambient light sensor" header,
//   {lux} for a reading, or null. Readings in "vendor" units (a 0..100
// percentage on some sensors) are mapped onto 0..10000 lux in log scale.
function parseMonitorLine(line) {
    var s = String(line || "");
    if (/No ambient light sensor/.test(s))
        return { sensor: false };
    var m = /Has ambient light sensor \(value: ([0-9.eE+-]+), unit: (\w+)\)/.exec(s);
    if (m)
        return { sensor: true, lux: toLux(parseFloat(m[1]), m[2]) };
    m = /Light changed: ([0-9.eE+-]+) \((\w+)\)/.exec(s);
    if (m)
        return { lux: toLux(parseFloat(m[1]), m[2]) };
    return null;
}

function toLux(v, unit) {
    if (!isFinite(v) || v < 0)
        return 0;
    if (unit === "vendor")
        return Math.pow(10, clamp(v, 0, 100) / 25) - 1;
    return v;
}

// `brightnessctl -m info` -> {device, max}, or null.
function parseInfo(text) {
    var f = String(text || "").trim().split("\n")[0].split(",");
    if (f.length < 5)
        return null;
    var max = parseInt(f[4], 10);
    if (!f[0] || !(max > 0))
        return null;
    return { device: f[0], max: max };
}

// Keyboard backlight in low light (macOS's "Adjust keyboard brightness in
// low light"): lit at the user's level in the dark, off in bright light.

var KBD_MIN_LEVEL = 0.05;
var KBD_DEFAULT_LEVEL = 0.5;

// Whether the keyboard should be lit: on at or below `onLux`, off at or
// above `offLux`, and in between it keeps `prev` (hysteresis, so a lamp
// flickering near one threshold doesn't flash the keys). `prev` null = no
// history yet: the midpoint decides.
function kbdLit(prev, lux, onLux, offLux) {
    if (lux <= onLux)
        return true;
    if (lux >= offLux)
        return false;
    if (prev === true || prev === false)
        return prev;
    return lux < (onLux + offLux) / 2;
}

function kbdTarget(lit, level) {
    return lit ? clamp(level > 0 ? level : KBD_DEFAULT_LEVEL, KBD_MIN_LEVEL, 1) : 0;
}

// A manual change to `actual`: the level to remember for the dark, or null
// when it was turned off (keep the old level; off is a moment's choice).
function kbdLearn(actual) {
    return actual > 0.02 ? clamp(actual, KBD_MIN_LEVEL, 1) : null;
}
