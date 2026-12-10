.pragma library

// Pure Dock logic: app matching, section building, pin edits, persisted
// state, magnification and Hyprland Lua. No QML types, so it is unit-tested.

var DEFAULT_PINS = ["org.gnome.Nautilus", "firefox", "com.mitchellh.ghostty",
                    "codium", "vesktop", "claude-desktop", "thunderbird"];

function lower(s) {
    return String(s === undefined || s === null ? "" : s).toLowerCase();
}

// Desktop-entry id for a window class (`appId`), or null. `entries`:
// [{id, startupClass, name}], id without ".desktop". Case-insensitive; first
// hit wins in the order exact id, startup class, id's last segment, appId's
// last segment as id, id prefixed "<segment>-".
function matchEntry(appId, entries) {
    var a = lower(appId);
    if (!a || !entries)
        return null;
    var aLast = a.split(".").pop();
    var i, id;
    for (i = 0; i < entries.length; i++)
        if (lower(entries[i].id) === a)
            return entries[i].id;
    for (i = 0; i < entries.length; i++)
        if (entries[i].startupClass && lower(entries[i].startupClass) === a)
            return entries[i].id;
    for (i = 0; i < entries.length; i++)
        if (lower(entries[i].id).split(".").pop() === a)
            return entries[i].id;
    for (i = 0; i < entries.length; i++)
        if (lower(entries[i].id) === aLast)
            return entries[i].id;
    for (i = 0; i < entries.length; i++) {
        id = lower(entries[i].id);
        if (aLast && id.indexOf(aLast + "-") === 0)
            return entries[i].id;
    }
    return null;
}

// The shell's own System Settings window has the class org.quickshell; it
// is shown as the orchard-settings entry when that entry exists.
var SETTINGS_CLASS = "org.quickshell";
var SETTINGS_ENTRY = "orchard-settings";

function appKey(appId, entries) {
    if (lower(appId) === SETTINGS_CLASS && (entries || []).some(function (e) { return e.id === SETTINGS_ENTRY; }))
        return SETTINGS_ENTRY;
    return matchEntry(appId, entries) || appId;
}

function byAddress(a, b) {
    return parseInt(a, 16) - parseInt(b, 16);
}

// Dock layout from the pin list and Hyprland windows
// ([{address, appKey, title, workspace, focusHistoryId}]).
function sections(pins, windows) {
    var order = [], apps = {}, minimized = [];
    var i, w, a;
    for (i = 0; i < (windows || []).length; i++) {
        w = windows[i];
        if (w.workspace === "special:minimized")
            minimized.push(w);
        if (!apps[w.appKey]) {
            apps[w.appKey] = { addrs: [], visible: false };
            order.push(w.appKey);
        }
        apps[w.appKey].addrs.push(w.address);
        if (w.workspace !== "special:hidden" && w.workspace !== "special:minimized")
            apps[w.appKey].visible = true;
    }
    function make(key, pinned) {
        var rec = apps[key];
        return {
            key: key,
            pinned: pinned,
            running: !!rec,
            windows: rec ? rec.addrs.slice() : [],
            hidden: !!rec && !rec.visible
        };
    }
    var pinned = [], running = [], seen = {};
    for (i = 0; i < (pins || []).length; i++) {
        seen[pins[i]] = true;
        pinned.push(make(pins[i], true));
    }
    for (i = 0; i < order.length; i++)
        if (!seen[order[i]])
            running.push(make(order[i], false));
    minimized.sort(function (x, y) { return byAddress(x.address, y.address); });
    return { pinned: pinned, running: running, minimized: minimized };
}

// Next window of an app to focus on a Dock click: the most recently used one
// when the focused window isn't the app's, else the next by address (wraps).
function nextWindow(windows, key, focusedAddress) {
    var mine = (windows || []).filter(function (w) { return w.appKey === key; });
    if (!mine.length)
        return null;
    // Parked windows are only candidates when nothing else is: focusing one
    // would make Hyprland overlay its special workspace.
    var live = mine.filter(function (w) { return w.workspace !== "special:minimized" && w.workspace !== "special:hidden"; });
    if (live.length)
        mine = live;
    mine.sort(function (x, y) { return x.focusHistoryId - y.focusHistoryId; });
    var addrs = mine.map(function (w) { return w.address; }).sort(byAddress);
    var at = addrs.indexOf(focusedAddress);
    if (at < 0)
        return mine[0].address;
    return addrs[(at + 1) % addrs.length];
}

function clamp(n, lo, hi) {
    return Math.max(lo, Math.min(hi, n));
}

function reorder(pins, from, to) {
    var out = pins.slice();
    if (!out.length)
        return out;
    var item = out.splice(clamp(from, 0, out.length - 1), 1)[0];
    out.splice(clamp(to, 0, out.length), 0, item);
    return out;
}

function unpin(pins, key) {
    return pins.filter(function (p) { return p !== key; });
}

// Inserts (or moves) key at index, clamped, without duplicating it; a
// missing index appends.
function pin(pins, key, index) {
    var out = unpin(pins, key);
    if (typeof index !== "number" || isNaN(index))
        index = out.length;
    out.splice(clamp(index, 0, out.length), 0, key);
    return out;
}

// Persisted state with a per-field fallback; never throws.
function parseState(text) {
    var data = null;
    try {
        data = JSON.parse(text);
    } catch (e) {
        data = null;
    }
    if (!data || typeof data !== "object")
        data = {};
    var pins = DEFAULT_PINS.slice();
    if (Array.isArray(data.pins)) {
        pins = [];
        data.pins.forEach(function (p) {
            if (typeof p === "string" && p !== "" && pins.indexOf(p) < 0)
                pins.push(p);
        });
    }
    return { pins: pins, magnify: data.magnify === true, autohide: data.autohide === true,
             iconSize: clampIconSize(data.iconSize) };
}

// Dock icon size (System Settings > Desktop & Dock > Size), in logical px.
var ICON_SIZE_DEFAULT = 48;
var ICON_SIZE_MIN = 32;
var ICON_SIZE_MAX = 80;

function clampIconSize(v) {
    if (typeof v !== "number" || !isFinite(v))
        return ICON_SIZE_DEFAULT;
    return Math.round(Math.max(ICON_SIZE_MIN, Math.min(ICON_SIZE_MAX, v)));
}

function serializeState(state) {
    return JSON.stringify(state, null, 2);
}

// Icon scale at `d` icons from the pointer: maxScale at 0, 1 from `range` on.
function magnify(d, maxScale, range) {
    if (d >= range)
        return 1;
    return 1 + (maxScale - 1) * (0.5 + 0.5 * Math.cos(Math.PI * d / range));
}

function validAddress(address) {
    return typeof address === "string" && /^0x[0-9a-fA-F]+$/.test(address);
}

// Lua for `hyprctl eval`; "" for an address that isn't a plain hex id, so
// nothing from window data is ever spliced into the Lua source. Every window
// floats, and focus alone leaves the stacking order as it is, so the window
// is also raised: otherwise it takes the keyboard while staying behind.
function focusLua(address) {
    if (!validAddress(address))
        return "";
    var w = 'window = "address:' + address + '"';
    return 'hl.dispatch(hl.dsp.focus({ ' + w + ' })) '
        + 'hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", ' + w + ' }))';
}

// Lua that parks a window on special:minimized, as Cmd+M does.
function minimizeLua(address) {
    if (!validAddress(address))
        return "";
    return 'hl.dispatch(hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = "address:'
        + address + '" }))';
}

// Address a Hyprland `minimized` event (data "ADDRESS,1") asks to park, as
// "0x..."; "" for an un-minimize request or anything malformed. Apps send
// this from their own minimize button, which Hyprland otherwise ignores.
function minimizeRequest(data) {
    var m = /^(?:0x)?([0-9a-fA-F]+),1$/.exec(String(data || ""));
    return m ? "0x" + m[1] : "";
}

// Moves a window (e.g. out of special:minimized) to a workspace, then focuses it.
function restoreLua(address, workspaceId) {
    if (!validAddress(address))
        return "";
    var ws = typeof workspaceId === "number" ? String(workspaceId) : JSON.stringify(String(workspaceId));
    return "hl.dispatch(hl.dsp.window.move({ workspace = " + ws + ', follow = false, window = "address:' + address + '" })) '
        + focusLua(address);
}

// Kind of a menu action ({focus: addr} -> "focus"); "" for none.
function actionKind(action) {
    if (!action || typeof action !== "object")
        return "";
    var k = Object.keys(action);
    return k.length ? k[0] : "";
}

// {address: title} for the menu's window list.
function titleMap(windows) {
    var out = {};
    (windows || []).forEach(function (w) { out[w.address] = w.title; });
    return out;
}

// Window class (appId) of an app's first window, or "" when it has none.
function appClass(windows, key) {
    var mine = (windows || []).filter(function (w) { return w.appKey === key; });
    return mine.length ? mine[0].appId : "";
}

// Lua that brings every parked (minimized/hidden) window of an app to a
// workspace, then focuses its most recent window; "" when there are none.
function showAllLua(windows, key, workspaceId) {
    var mine = (windows || []).filter(function (w) { return w.appKey === key; });
    if (!mine.length)
        return "";
    var lua = mine.filter(function (w) { return w.workspace === "special:minimized" || w.workspace === "special:hidden"; })
        .map(function (w) { return restoreLua(w.address, workspaceId); }).join(" ");
    return (lua + " " + focusLua(nextWindow(windows, key, ""))).trim();
}

function item(label, action) {
    return { label: label, action: action, separator: false };
}

function separator() {
    return { label: "", action: null, separator: true };
}

// Right-click menu (MenuSurface item shape). `titles`: {address: title}.
function menuModel(app, titles) {
    var key = app.key;
    var opts = { label: "Options", action: null, separator: false, children: [
        app.pinned ? item("Remove from Dock", { unpin: key }) : item("Keep in Dock", { pin: key })
    ] };
    var out = [];
    if (!app.running)
        return [opts, item("Open", { open: key })];
    (app.windows || []).forEach(function (addr) {
        out.push(item((titles && titles[addr]) || key, { focus: addr }));
    });
    if (out.length)
        out.push(separator());
    out.push(opts, separator(),
             item("Show All Windows", { showAll: key }),
             item("Hide", { hide: key }),
             item("Quit", { quit: key }));
    return out;
}

// Flat Dock row from sections(): [{kind: "app", app} | {kind: "sep"} |
// {kind: "min", window: {address, appKey}} | {kind: "trash"}]. The
// pinned|running separator shows only when running apps exist; one separator
// precedes the trailing group (minimized thumbnails, Trash) when it is
// non-empty, so no two separators are ever adjacent.
function layoutItems(sec, hasTrash) {
    var out = [];
    sec.pinned.forEach(function (a) { out.push({ kind: "app", app: a }); });
    if (sec.running.length) {
        out.push({ kind: "sep" });
        sec.running.forEach(function (a) { out.push({ kind: "app", app: a }); });
    }
    if (sec.minimized.length || hasTrash)
        out.push({ kind: "sep" });
    sec.minimized.forEach(function (w) {
        out.push({ kind: "min", window: { address: w.address, appKey: w.appKey } });
    });
    if (hasTrash)
        out.push({ kind: "trash" });
    return out;
}

// Centres and total width of the un-magnified row, so pointer distances don't
// depend on the (growing) magnified layout. Apps and Trash are iconW wide,
// minimized thumbnails thumbW, separators sepW, with `spacing` between items.
function restCentres(items, iconW, sepW, spacing, thumbW) {
    var x = 0, centres = [];
    items.forEach(function (it, i) {
        var w = it.kind === "sep" ? sepW : (it.kind === "min" ? thumbW : iconW);
        centres.push(x + w / 2);
        x += w + (i < items.length - 1 ? spacing : 0);
    });
    return { centres: centres, total: x };
}

// Thumbnail size fitting a (sw x sh) source into boxW x boxH, keeping aspect.
function thumbSize(sw, sh, boxW, boxH) {
    if (!(sw > 0 && sh > 0))
        return { width: boxW, height: boxH };
    var k = Math.min(boxW / sw, boxH / sh);
    return { width: sw * k, height: sh * k };
}

// Drops launches whose window has appeared or that outlived `timeoutMs`.
// `launching`: {key: startMs}; returns a new object.
function pruneLaunches(launching, windows, now, timeoutMs) {
    var live = {}, out = {};
    (windows || []).forEach(function (w) { live[w.appKey] = true; });
    Object.keys(launching || {}).forEach(function (k) {
        if (!live[k] && now - launching[k] < timeoutMs)
            out[k] = launching[k];
    });
    return out;
}

// Insertion index for a dragged icon: how many of the other pinned icons'
// rest centres lie left of the pointer. `centres` excludes the dragged icon,
// so the result is valid for D.reorder / D.pin.
function dropIndex(px, centres) {
    var n = 0;
    (centres || []).forEach(function (c) {
        if (c < px)
            n++;
    });
    return n;
}

// What a drop does: "reorder" / "pin" inside the pinned area (x in
// [areaLeft, areaRight], y no more than one icon-height above the slab top),
// "unpin" for a pinned app dropped higher than that, else "cancel" (an
// unpinned app dragged far above the slab snaps back, as on macOS).
function classifyDrop(px, py, slabTop, iconH, areaLeft, areaRight, pinned) {
    if (py < slabTop - iconH)
        return pinned ? "unpin" : "cancel";
    if (px < areaLeft || px > areaRight)
        return "cancel";
    return pinned ? "reorder" : "pin";
}
