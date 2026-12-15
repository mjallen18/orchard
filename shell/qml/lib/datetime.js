.pragma library

// System Settings > Date & Time and Language & Region: argv builders and
// parsers for timedatectl / localectl, the zone search, and the week-start
// choice. Pure.

var DASH = "—";

// IANA zone ids: "Europe/Berlin", "America/Argentina/Buenos_Aires", "UTC",
// "Etc/GMT+5". Anything else is refused, so no argv is built from it.
function validZone(zone) {
    return typeof zone === "string" && /^[A-Za-z0-9_+-]+(\/[A-Za-z0-9_+-]+){0,2}$/.test(zone);
}

function showArgs() {
    return ["timedatectl", "show", "-p", "Timezone", "-p", "CanNTP", "-p", "NTP", "-p", "NTPSynchronized"];
}

function zonesArgs() {
    return ["timedatectl", "list-timezones"];
}

// Needs the user to be allowed by polkit (the agent asks for a password).
function setNtpArgs(on) {
    return ["timedatectl", "set-ntp", on ? "true" : "false"];
}

function setZoneArgs(zone) {
    return validZone(zone) ? ["timedatectl", "set-timezone", zone] : [];
}

function localeArgs() {
    return ["localectl", "status"];
}

// `timedatectl show -p …` -> {zone, canNtp, ntp, synced}.
function parseShow(text) {
    var kv = {};
    String(text || "").split("\n").forEach(function (line) {
        var i = line.indexOf("=");
        if (i > 0)
            kv[line.slice(0, i)] = line.slice(i + 1).trim();
    });
    return {
        zone: kv.Timezone || "",
        canNtp: kv.CanNTP === "yes",
        ntp: kv.NTP === "yes",
        synced: kv.NTPSynchronized === "yes"
    };
}

// `timedatectl list-timezones` -> ["Africa/Abidjan", …] (valid ids only).
function parseZones(text) {
    return String(text || "").split("\n").map(function (l) { return l.trim(); }).filter(validZone);
}

// Zones matching every word of `query` (case aside, "_" and "/" as spaces),
// the ones whose last part starts with the first word first; at most `max`.
function filterZones(zones, query, max) {
    var words = String(query || "").toLowerCase().replace(/[_/]+/g, " ").split(/\s+/).filter(function (w) { return w !== ""; });
    var scored = [];
    (zones || []).forEach(function (z) {
        var hay = z.toLowerCase().replace(/[_/]+/g, " ");
        for (var i = 0; i < words.length; i++)
            if (hay.indexOf(words[i]) < 0)
                return;
        var city = z.split("/").pop().toLowerCase().replace(/_/g, " ");
        scored.push({ zone: z, rank: words.length > 0 && city.indexOf(words[0]) === 0 ? 0 : 1 });
    });
    scored.sort(function (a, b) { return a.rank - b.rank; });
    return scored.slice(0, max || 40).map(function (s) { return s.zone; });
}

// "America/Argentina/Buenos_Aires" -> "Buenos Aires · America/Argentina".
function zoneTitle(zone) {
    var parts = String(zone || "").split("/");
    var city = parts.pop().replace(/_/g, " ");
    return parts.length > 0 ? city + " · " + parts.join("/") : city;
}

// `localectl status` -> "en_US" from "System Locale: LANG=en_US.UTF-8";
// "" when none is set.
function parseLocale(text) {
    var m = /LANG=([A-Za-z]+(?:_[A-Za-z]+)?)/.exec(String(text || ""));
    return m ? m[1] : "";
}

// The menu-bar clock's pieces, from the preferences' values.
function clockOptions(values) {
    var v = values || {};
    return {
        hour24: v["clock.hour24"] === true,
        weekday: v["clock.showWeekday"] !== false,
        date: v["clock.showDate"] !== false,
        seconds: v["clock.showSeconds"] === true
    };
}

// Week start: the preference ("auto", "sunday", "monday", "saturday") as
// Qt's firstDayOfWeek (0 = Sunday); "auto" keeps the locale's.
var WEEK_STARTS = [
    { id: "auto", label: "Automatic" },
    { id: "sunday", label: "Sunday" },
    { id: "monday", label: "Monday" },
    { id: "saturday", label: "Saturday" }
];

function firstDay(pref, localeDay) {
    return pref === "sunday" ? 0 : pref === "monday" ? 1 : pref === "saturday" ? 6 : localeDay;
}

// A failed timedatectl: polkit said no, or the zone is set by the system
// configuration (NixOS time.timeZone), else the command's first line.
function failure(stderr) {
    var t = String(stderr || "").trim();
    if (/not authori[sz]ed|access denied|interactive authentication required/i.test(t))
        return "Changing this needs an administrator's approval.";
    if (/read-only|failed to set time zone|failed to set ntp/i.test(t) && /timezone|time zone/i.test(t))
        return "The time zone is set by your system configuration (time.timeZone) and can't be changed here.";
    return t.split("\n")[0] || "The change was refused.";
}
