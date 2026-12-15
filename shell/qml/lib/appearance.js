.pragma library

// Light and dark mode, Auto's schedule and the accent colours (System
// Settings > Appearance). Pure, so it is unit-tested.

// macOS's accent colours: [dark mode, light mode].
var ACCENTS = {
    "blue": ["#0a84ff", "#007aff"],
    "purple": ["#bf5af2", "#af52de"],
    "pink": ["#ff375f", "#ff2d55"],
    "red": ["#ff453a", "#ff3b30"],
    "orange": ["#ff9f0a", "#ff9500"],
    "yellow": ["#ffd60a", "#ffcc00"],
    "green": ["#30d158", "#28cd41"],
    "graphite": ["#98989d", "#8e8e93"]
};

var ACCENT_NAMES = ["blue", "purple", "pink", "red", "orange", "yellow", "green", "graphite"];

function accent(name, dark) {
    var a = ACCENTS[name] || ACCENTS["blue"];
    return dark ? a[0] : a[1];
}

// "HH:MM" -> minutes after midnight, or -1.
function minutes(hhmm) {
    var m = /^([01][0-9]|2[0-3]):([0-5][0-9])$/.exec(String(hhmm));
    return m ? Number(m[1]) * 60 + Number(m[2]) : -1;
}

// Whether `mode` ("light", "dark" or "auto") is dark at `now` (minutes after
// midnight). Auto is light from `lightAt` until `darkAt` (either order, so a
// light span may cross midnight); equal or broken times mean dark.
function isDark(mode, lightAt, darkAt, now) {
    if (mode === "light")
        return false;
    if (mode !== "auto")
        return true;
    var l = minutes(lightAt), d = minutes(darkAt);
    if (l < 0 || d < 0 || l === d)
        return true;
    var light = l < d ? (now >= l && now < d) : (now >= l || now < d);
    return !light;
}

// Whether `now` (minutes since midnight) is in the window that starts at
// `from` and ends at `to` ("HH:MM"; it may cross midnight). An empty window
// (from == to) or a bad time is never in.
function inWindow(from, to, now) {
    var f = minutes(from), t = minutes(to);
    if (f < 0 || t < 0 || f === t)
        return false;
    return f < t ? (now >= f && now < t) : (now >= f || now < t);
}

// Milliseconds from `now` (a Date) until the next whole minute, for the
// timer that re-checks Auto.
function msToNextMinute(now) {
    return 60000 - (now.getSeconds() * 1000 + now.getMilliseconds());
}
