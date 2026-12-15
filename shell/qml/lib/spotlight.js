.pragma library

// Pure Spotlight logic: query classification, app ranking, qalc/LocalSearch
// output parsing, result grouping, selection merge and recents. No QML types,
// so it is unit-tested.

var DAY7 = 7 * 24 * 3600 * 1000;
var MAX_RECENTS = 50;

function lower(s) {
    return String(s === undefined || s === null ? "" : s).toLowerCase();
}

var SCHEME_RE = /^[a-z][a-z0-9+.\-]*:\/\/\S+$/i;
var DOMAIN_RE = /^[a-z0-9]([a-z0-9\-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9\-]*[a-z0-9])?)*\.(com|org|net|io|dev|app|gov|edu|me|co|uk|de|fr|nl|eu|ca|au|us|info|xyz|ai|tv|gg)(\/\S*)?$/i;

// Bare domains only count with an allow-listed TLD, so file names like
// report.pdf stay file searches.
// {text (trimmed), url (scheme://... or bare domain with https://, else
// null), maths (looks calculable; never for a url)}.
function classify(query) {
    var text = String(query === undefined || query === null ? "" : query).trim();
    var url = null;
    if (SCHEME_RE.test(text))
        url = text;
    else if (DOMAIN_RE.test(text))
        url = "https://" + text;
    var maths = false;
    if (!url) {
        maths = /[0-9+\-*\/^%()=]/.test(text) || /\S\s+(in|to)\s+\S/i.test(text)
            || ["pi", "e", "tau", "phi"].indexOf(text.toLowerCase()) >= 0;
    }
    return { text: text, url: url, maths: maths };
}

// qalc reads the word "in" as inches; unit conversion wants "to".
function qalcInput(text) {
    return String(text).replace(/(\s)in(?=\s)/gi, "$1to");
}

// Last non-empty line of `qalc -t` stdout, or null when it is not a usable
// answer (empty, an error/warning, or just the input echoed back).
function qalcResult(input, stdout) {
    var lines = String(stdout || "").split("\n");
    var line = "";
    for (var i = lines.length - 1; i >= 0; i--) {
        if (lines[i].trim() !== "") { line = lines[i].trim(); break; }
    }
    line = line.replace(/^(≈|=)\s*/, "");
    if (!line || /error|warning/i.test(line))
        return null;
    if (line.replace(/\s+/g, "") === String(input).replace(/\s+/g, ""))
        return null;
    return line;
}

// Program name of a desktop Exec line: basename of the first token that is
// neither `env` nor VAR=value, field codes (%u %F ...) dropped. Matching the
// whole line would hit store-path fragments ("nix", "store", hashes).
function execName(exec) {
    var toks = String(exec === undefined || exec === null ? "" : exec).replace(/%[a-zA-Z%]/g, " ")
        .split(/\s+/).filter(function (t) { return t !== ""; });
    for (var i = 0; i < toks.length; i++) {
        var t = toks[i].replace(/^["']|["']$/g, "");
        if (t === "env" || /^[A-Za-z_][A-Za-z0-9_]*=/.test(t))
            continue;
        return t.split("/").pop();
    }
    return "";
}

// Apps matching `query`, best first. apps: [{key, name, genericName,
// keywords, exec, noDisplay}]; recents: {key: epoch ms}.
function rankApps(apps, query, recents, now, limit) {
    var q = lower(String(query).trim());
    if (!q)
        return [];
    function prefixOrWord(s) {
        s = lower(s);
        if (s.indexOf(q) === 0) return 2;
        if (s.indexOf(" " + q) >= 0 || s.indexOf("-" + q) >= 0) return 1;
        return 0;
    }
    var out = [], i, a, score, f, fields, j;
    for (i = 0; i < (apps || []).length; i++) {
        a = apps[i];
        if (a.noDisplay)
            continue;
        score = 0;
        f = prefixOrWord(a.name);
        if (f === 2) score = 400;
        else if (f === 1) score = 300;
        fields = [a.genericName, execName(a.exec)].concat(a.keywords || []);
        if (!score) {
            for (j = 0; j < fields.length; j++)
                if (prefixOrWord(fields[j]) > 0) { score = 200; break; }
        }
        if (!score) {
            fields.push(a.name);
            for (j = 0; j < fields.length; j++)
                if (lower(fields[j]).indexOf(q) >= 0) { score = 100; break; }
        }
        if (!score)
            continue;
        if (recents && recents[a.key] !== undefined)
            score += Math.min(50, 50 * Math.exp(-(now - recents[a.key]) / DAY7));
        out.push({ key: a.key, score: score, name: lower(a.name) });
    }
    out.sort(function (x, y) {
        return y.score - x.score || (x.name < y.name ? -1 : x.name > y.name ? 1 : 0);
    });
    return out.slice(0, limit).map(function (x) { return { key: x.key, score: x.score }; });
}

// File hits from `localsearch search` stdout. Format-agnostic: every
// file://... token, decoded, de-duplicated (first wins), up to `limit`.
function parseFiles(stdout, limit) {
    var toks = String(stdout || "").match(/file:\/\/[^\s\x00-\x1f]+/g) || [];
    var seen = {}, out = [];
    for (var i = 0; i < toks.length && (limit === undefined || out.length < limit); i++) {
        var p = toks[i].slice(7);
        try { p = decodeURIComponent(p); } catch (e) { /* keep raw */ }
        if (seen[p])
            continue;
        seen[p] = true;
        var cut = p.lastIndexOf("/");
        out.push({ path: p, name: p.slice(cut + 1),
                   folder: cut <= 0 ? "/" : p.slice(0, cut) });
    }
    return out;
}

// rankApps output ({key, score}) joined back to the app list: [{key, name}].
function appRows(ranked, apps) {
    var byKey = {};
    (apps || []).forEach(function (a) { byKey[a.key] = a; });
    return (ranked || []).filter(function (r) { return byKey[r.key]; })
        .map(function (r) { return { key: r.key, name: byKey[r.key].name }; });
}

function webUrl(text) {
    return "https://duckduckgo.com/?q=" + encodeURIComponent(text);
}

// Result sections for the panel. q: {text, url}; apps: [{key, name, icon}];
// maths: string|null; files: [{path, name, folder}].
function sections(q, apps, maths, files, clips) {
    if (!q || !q.text)
        return [];
    // The clipboard history replaces everything else (lib/clipboard.js).
    if (clips)
        return clips.length ? [{ title: "Clipboard", items: clips }] : [];
    var appItems = (apps || []).map(function (a) {
        return { id: "app:" + a.key, kind: "app", label: a.name, detail: "Application",
                 icon: a.icon, payload: a.key };
    });
    var fileItems = (files || []).map(function (f) {
        return { id: "file:" + f.path, kind: "file", label: f.name, detail: f.folder,
                 icon: "", payload: f.path };
    });
    var mathsItem = maths ? { id: "maths", kind: "maths", label: maths, detail: q.text,
                              icon: "", payload: maths } : null;
    var urlItem = q.url ? { id: "url", kind: "url", label: q.url, detail: "Open in browser",
                            icon: "", payload: q.url } : null;
    var top = urlItem || appItems[0] || mathsItem || fileItems[0] || null;
    function without(list) {
        return list.filter(function (x) { return x !== top; });
    }
    var out = [];
    function add(title, items) {
        if (items.length) out.push({ title: title, items: items });
    }
    if (top) out.push({ title: "Top Hit", items: [top] });
    add("Applications", without(appItems));
    add("Calculator", without(mathsItem ? [mathsItem] : []));
    add("Documents", without(fileItems));
    out.push({ title: "Search the Web", items: [{
        id: "web", kind: "web", label: "Search the web for “" + q.text + "”",
        detail: "", icon: "", payload: webUrl(q.text) }] });
    return out;
}

function flatten(secs) {
    var out = [];
    for (var i = 0; i < secs.length; i++)
        out = out.concat(secs[i].items);
    return out;
}

// Index to select after the list changed: keep `oldId` only once the user
// has moved the selection.
function mergeSelection(oldId, items, touched) {
    if (!touched || oldId === null || oldId === undefined)
        return 0;
    for (var i = 0; i < items.length; i++)
        if (items[i].id === oldId)
            return i;
    return 0;
}

function acceptAnswer(gen, latestGen) {
    return gen === latestGen;
}

function parseRecents(text) {
    var o;
    try { o = JSON.parse(text); } catch (e) { return {}; }
    var out = {};
    if (!o || typeof o !== "object" || Array.isArray(o))
        return out;
    for (var k in o)
        if (typeof o[k] === "number" && isFinite(o[k]))
            out[k] = o[k];
    return out;
}

// New object with `key` stamped `now`, keeping only the 50 most recent.
function recordLaunch(recents, key, now) {
    var out = {}, k;
    for (k in recents) out[k] = recents[k];
    out[key] = now;
    var keys = Object.keys(out).sort(function (a, b) { return out[b] - out[a]; });
    for (var i = MAX_RECENTS; i < keys.length; i++)
        delete out[keys[i]];
    return out;
}

function serializeRecents(recents) {
    return JSON.stringify(recents);
}
