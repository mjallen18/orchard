.pragma library

// Pure notification logic: app-key resolution, banner policy, history list
// operations, persistence parsing and StyledText sanitising. No QML types,
// so it is unit-tested. List functions never mutate their inputs.
//
// Entry: {id, key, appName, appIcon, summary, body, image, urgency, time, live}

function lower(s) {
    return String(s === undefined || s === null ? "" : s).toLowerCase();
}

// {desktopEntry, appName} -> launcher entry key (or a window key), else "".
function appKeyFor(n, entries, windowKeys) {
    var de = String((n && n.desktopEntry) || "");
    if (de.slice(-8) === ".desktop")
        de = de.slice(0, -8);
    var list = entries || [];
    var i;
    if (de !== "") {
        for (i = 0; i < list.length; i++)
            if (list[i].key === de)
                return de;
    }
    var name = lower(n && n.appName);
    if (name === "")
        return "";
    for (i = 0; i < list.length; i++)
        if (lower(list[i].key) === name || lower(list[i].name) === name)
            return list[i].key;
    var wk = windowKeys || [];
    for (i = 0; i < wk.length; i++)
        if (lower(wk[i]) === name)
            return wk[i];
    return "";
}

function groupKey(entry) {
    return entry.key ? entry.key : "name:" + lower(entry.appName);
}

// 0 means sticky. Client timeouts only ever shorten the default.
function bannerTimeoutMs(urgency, expireTimeout, defMs) {
    if (urgency === "critical")
        return 0;
    if (expireTimeout > 0 && expireTimeout < defMs)
        return expireTimeout;
    return defMs;
}

function showsBanner(urgency, focusOn, centreOpen) {
    if (centreOpen)
        return false;
    return urgency === "critical" || !focusOn;
}

// The key a notification's app is muted by: its desktop entry, else its name.
function muteKey(e) {
    return e.key !== "" ? e.key : e.appName;
}

// Whether a banner may show for entry `e` under the user's settings. A
// critical notification always does, as it does through Focus.
function bannerAllowed(e, bannersOn, muted) {
    if (e.urgency === "critical")
        return true;
    return bannersOn && muted.indexOf(muteKey(e)) < 0;
}

// The apps the Notifications pane lists: every app in `history` once, plus
// muted ones that have nothing in it, by name. [{key, name, icon, muted}]
function appsOf(history, muted) {
    var seen = {};
    var out = [];
    history.forEach(function (e) {
        var k = muteKey(e);
        if (seen[k])
            return;
        seen[k] = true;
        out.push({ key: k, name: e.appName !== "" ? e.appName : k, icon: e.appIcon, muted: muted.indexOf(k) >= 0 });
    });
    muted.forEach(function (k) {
        if (!seen[k])
            out.push({ key: k, name: k, icon: "", muted: true });
    });
    out.sort(function (a, b) {
        return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : a.name.toLowerCase() > b.name.toLowerCase() ? 1 : 0;
    });
    return out;
}

function relativeTime(thenMs, nowMs) {
    var d = nowMs - thenMs;
    if (d < 60000)
        return "now";
    var m = Math.floor(d / 60000);
    if (m < 60)
        return m + "m ago";
    var h = Math.floor(m / 60);
    if (h < 24)
        return h + "h ago";
    return Math.floor(h / 24) + "d ago";
}

// Same id replaces at its index, else prepend.
function upsert(list, entry) {
    var out = list.slice();
    for (var i = 0; i < out.length; i++) {
        if (out[i].id === entry.id) {
            out[i] = entry;
            return out;
        }
    }
    out.unshift(entry);
    return out;
}

function removeId(list, id) {
    return list.filter(function (e) { return e.id !== id; });
}

function removeGroup(list, gkey) {
    return list.filter(function (e) { return groupKey(e) !== gkey; });
}

// Input newest first: drop too-old entries, keep the newest `max`.
function trim(list, nowMs, max, maxAgeMs) {
    return list.filter(function (e) { return nowMs - e.time <= maxAgeMs; }).slice(0, max);
}

// Newest group first (by its newest item); items newest first.
function groups(list) {
    var sorted = list.slice().sort(function (a, b) { return b.time - a.time; });
    var out = [];
    var byKey = {};
    sorted.forEach(function (e) {
        var k = groupKey(e);
        if (!Object.prototype.hasOwnProperty.call(byKey, k)) {
            byKey[k] = {gkey: k, appName: e.appName, key: e.key, items: []};
            out.push(byKey[k]);
        }
        byKey[k].items.push(e);
    });
    return out;
}

// Banners newest first; consecutive same-group banners collapse to a stack.
// `skey` is unique and stable per stack: gkey + "#" + occurrence among stacks
// of that group (0 = newest run), since a group can recur as A,B,A.
function bannerStacks(banners, max) {
    var out = [];
    var seen = {};
    for (var i = 0; i < banners.length; i++) {
        var k = groupKey(banners[i]);
        var last = out.length ? out[out.length - 1] : null;
        if (last && last.gkey === k) {
            last.count++;
        } else {
            if (out.length >= max)
                break;
            var n = Object.prototype.hasOwnProperty.call(seen, k) ? seen[k] : 0;
            seen[k] = n + 1;
            out.push({gkey: k, skey: k + "#" + n, top: banners[i], count: 1});
        }
    }
    return out;
}

// Ids of the `occurrence`-th run (0 = newest) of consecutive banners in group
// `gkey`, matching bannerStacks' skey numbering.
function stackIds(banners, gkey, occurrence) {
    var out = [];
    var run = -1;
    var prev = null;
    for (var i = 0; i < banners.length; i++) {
        var k = groupKey(banners[i]);
        if (k === gkey && prev !== gkey)
            run++;
        prev = k;
        if (k === gkey && run === occurrence)
            out.push(banners[i].id);
    }
    return out;
}

function serializeHistory(list) {
    return JSON.stringify(list.map(function (e) {
        return {id: e.id, key: e.key, appName: e.appName, appIcon: e.appIcon,
                summary: e.summary, body: e.body, urgency: e.urgency, time: e.time};
    }));
}

function str(v) {
    return typeof v === "string" ? v : "";
}

function parseHistory(text, nowMs) {
    var data;
    try {
        data = JSON.parse(text);
    } catch (e) {
        return [];
    }
    if (!Array.isArray(data))
        return [];
    var out = [];
    // Restored entries get unique negative ids (-1, -2, ... in file order):
    // the server restarts its ids at 1, so a stored id could otherwise match
    // an unrelated new notification.
    data.forEach(function (o) {
        if (!o || typeof o !== "object" || typeof o.id !== "number" || typeof o.time !== "number")
            return;
        if (o.time > nowMs + 60000)
            return;
        out.push({id: -(out.length + 1), key: str(o.key), appName: str(o.appName), appIcon: str(o.appIcon),
                  summary: str(o.summary), body: str(o.body), image: "",
                  urgency: (o.urgency === "low" || o.urgency === "critical") ? o.urgency : "normal",
                  time: o.time, live: false});
    });
    return out;
}

function serializeFocus(on) {
    return JSON.stringify({on: on === true});
}

function parseFocus(text) {
    try {
        var o = JSON.parse(text);
        return !!o && o.on === true;
    } catch (e) {
        return false;
    }
}

// StyledText-safe body: keep <b> <i> <u> (no attributes), <br> and literal newlines -> <br> (StyledText collapses "\n"),
// drop other tags (keeping inner text), escape stray < > and &.
function sanitizeBody(text) {
    if (typeof text !== "string")
        return "";
    var s = text.replace(/<br\s*\/?>/gi, "<br>").replace(/\r?\n/g, "<br>");
    // Placeholders for kept tags so escaping can't touch them.
    var kept = [];
    s = s.replace(/<\/?(?:[biu]|br)>/gi, function (m) {
        kept.push(m);
        return "\u0000" + (kept.length - 1) + "\u0001";
    });
    s = s.replace(/<\/?[a-zA-Z][^<>]*>/g, "");
    s = s.replace(/&(?!(?:[a-zA-Z][a-zA-Z0-9]*|#[0-9]+|#[xX][0-9a-fA-F]+);)/g, "&amp;");
    s = s.replace(/</g, "&lt;").replace(/>/g, "&gt;");
    return s.replace(/\u0000(\d+)\u0001/g, function (m, i) { return kept[Number(i)]; });
}
