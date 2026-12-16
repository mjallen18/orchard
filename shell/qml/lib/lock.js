.pragma library
.import "notifications.js" as N

// Pure lock-screen and login-screen logic: the notification summary shown
// while locked, date/time text, avatar monogram and Caps Lock detection.
// No QML types, so it is unit-tested.

var DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
var MONTHS = ["January", "February", "March", "April", "May", "June", "July",
    "August", "September", "October", "November", "December"];

// Notifications received since the lock started, grouped by app, newest
// group first. While focus is on only critical entries are kept.
function lockGroups(history, lockStartMs, focusOn) {
    var kept = (history || []).filter(function (e) {
        return e.time >= lockStartMs && (!focusOn || e.urgency === "critical");
    });
    kept.sort(function (a, b) { return b.time - a.time; });
    var out = [];
    var index = {};
    kept.forEach(function (e) {
        var k = N.groupKey(e);
        if (Object.prototype.hasOwnProperty.call(index, k)) {
            out[index[k]].count++;
            return;
        }
        index[k] = out.length;
        // Entries are newest first, so the first one seen sets icon and time.
        out.push({gkey: k, appName: e.appName, appIcon: e.appIcon, count: 1, time: e.time});
    });
    return out;
}

function countLabel(n) {
    return n === 1 ? "1 notification" : n + " notifications";
}

// English names regardless of locale, e.g. "Monday 8 December".
function dateLine(date) {
    return DAYS[date.getDay()] + " " + date.getDate() + " " + MONTHS[date.getMonth()];
}

// 12-hour clock without AM/PM or a leading hour zero, e.g. "9:41", "12:05".
function timeText(date) {
    var h = date.getHours() % 12;
    if (h === 0)
        h = 12;
    var m = date.getMinutes();
    return h + ":" + (m < 10 ? "0" : "") + m;
}

function monogram(name) {
    return String(name || "").charAt(0).toUpperCase();
}

// Bad JSON or an unexpected shape reads as Caps Lock off.
function capsLockOn(devicesJsonText) {
    try {
        var kb = JSON.parse(devicesJsonText).keyboards;
        return Array.isArray(kb) && kb.some(function (k) { return k && k.capsLock === true; });
    } catch (e) {
        return false;
    }
}

// The name to show for the signed-in account (Apple menu, lock screen):
// its displayName from Machine.users, else displayName when it is the
// configured loginUser, else the account name itself.
function accountName(users, user, loginUser, displayName) {
    var list = users || [];
    for (var i = 0; i < list.length; i++) {
        if (list[i].name === user && list[i].displayName)
            return list[i].displayName;
    }
    if (user === loginUser && displayName)
        return displayName;
    return user || displayName || loginUser || "";
}
