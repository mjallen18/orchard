.pragma library

// Pure logic of the settings model (docs/settings-model.md): the schema,
// resolving defaults.json + overrides.json, setting and resetting keys,
// migrating the old state files, and the Nix export. No QML types, so it is
// unit-tested.

var VERSION = 1;

// key -> {type, default, nix (option under programs.orchard, "" = none),
// route}. `type`: "bool", "int" (+ min/max), "number" (+ min/max, two
// decimals), "enum" (one of `values`), "time" ("HH:MM", 24-hour), "font" (a family name: no quotes,
// commas, backslashes or control characters, which the theme files and
// dconf can't carry), "strings" (unique non-empty strings) or "wallpaper"
// ("" = the configured one, "bing", or an absolute path). Route
// "compositor" keys carry `hypr`, the input option orchard.set_input
// (hypr/base.lua) sets; route "theme" keys are applied together by
// orchard-theme (lib/themeCmd.nix), in THEME_ARGS order, with
// appearance.mode resolved to light or dark (Auto by its schedule). Route
// "service" keys are daemons' settings, written by orchard-services
// (lib/serviceCmd.nix) as `service`'s arguments, in SERVICE_ARGS order; an
// int with `never: 0` is a timer where 0 is null in Nix, and keys with a
// `group` export as one Nix attrset. The home-manager options mirror these defaults; the
// prefs-defaults check fails when they differ.
var SCHEMA = {
    "wallpaper": { type: "wallpaper", default: "", nix: "wallpaper", route: "shell" },
    "display.autoBrightness": { type: "bool", default: false, nix: "display.autoBrightness", route: "shell" },
    "keyboard.autoBacklight": { type: "bool", default: false, nix: "keyboard.autoBacklight", route: "shell" },
    "dock.pins": {
        type: "strings",
        default: ["org.gnome.Nautilus", "firefox", "com.mitchellh.ghostty", "codium", "vesktop",
                  "claude-desktop", "thunderbird"],
        nix: "dock.pins", route: "shell"
    },
    // The menu-bar clock (System Settings > Date & Time) and the calendar's
    // week start (Language & Region).
    "clock.hour24": { type: "bool", default: false, nix: "clock.hour24", route: "shell" },
    "clock.showWeekday": { type: "bool", default: true, nix: "clock.showWeekday", route: "shell" },
    "clock.showDate": { type: "bool", default: true, nix: "clock.showDate", route: "shell" },
    "clock.showSeconds": { type: "bool", default: false, nix: "clock.showSeconds", route: "shell" },
    "region.firstWeekday": {
        type: "enum", values: ["auto", "sunday", "monday", "saturday"], default: "auto",
        nix: "region.firstWeekday", route: "shell"
    },
    // Screenshots and recordings (the Cmd+Shift+5 toolbar's Options;
    // orchard-screenshot reads them over IPC when a bind runs it).
    "screenshot.location": {
        type: "enum", values: ["pictures", "desktop", "documents", "clipboard"], default: "pictures",
        nix: "screenshot.location", route: "shell"
    },
    "screenshot.delay": { type: "int", min: 0, max: 30, default: 0, nix: "screenshot.delay", route: "shell" },
    "screenshot.pointer": { type: "bool", default: false, nix: "screenshot.pointer", route: "shell" },
    // Spotlight's clipboard history; off until asked for, since it keeps
    // everything copied (passwords included).
    "clipboard.history": { type: "bool", default: false, nix: "clipboard.history", route: "shell" },
    // What each screen corner does (lib/hotcorners.js ACTIONS).
    "hotcorners.topLeft": {
        type: "enum", values: ["none", "missioncontrol", "notifications", "spotlight", "screenshot", "lock"],
        default: "none", nix: "hotCorners.topLeft", route: "shell"
    },
    "hotcorners.topRight": {
        type: "enum", values: ["none", "missioncontrol", "notifications", "spotlight", "screenshot", "lock"],
        default: "none", nix: "hotCorners.topRight", route: "shell"
    },
    "hotcorners.bottomLeft": {
        type: "enum", values: ["none", "missioncontrol", "notifications", "spotlight", "screenshot", "lock"],
        default: "none", nix: "hotCorners.bottomLeft", route: "shell"
    },
    "hotcorners.bottomRight": {
        type: "enum", values: ["none", "missioncontrol", "notifications", "spotlight", "screenshot", "lock"],
        default: "none", nix: "hotCorners.bottomRight", route: "shell"
    },
    "dock.magnify": { type: "bool", default: false, nix: "dock.magnify", route: "shell" },
    "dock.autohide": { type: "bool", default: false, nix: "dock.autohide", route: "shell" },
    "dock.iconSize": { type: "int", min: 32, max: 80, default: 48, nix: "dock.iconSize", route: "shell" },
    // Hyprland's own defaults, except natural scrolling on trackpads.
    "keyboard.repeatRate": {
        type: "int", min: 5, max: 60, default: 25, nix: "keyboard.repeatRate",
        route: "compositor", hypr: "repeat_rate"
    },
    "keyboard.repeatDelay": {
        type: "int", min: 150, max: 1500, default: 600, nix: "keyboard.repeatDelay",
        route: "compositor", hypr: "repeat_delay"
    },
    "pointer.speed": {
        type: "number", min: -1, max: 1, default: 0, nix: "pointer.speed",
        route: "compositor", hypr: "sensitivity"
    },
    "trackpad.tapToClick": {
        type: "bool", default: true, nix: "trackpad.tapToClick",
        route: "compositor", hypr: "touchpad.tap_to_click"
    },
    "trackpad.naturalScroll": {
        type: "bool", default: true, nix: "trackpad.naturalScroll",
        route: "compositor", hypr: "touchpad.natural_scroll"
    },
    "mouse.naturalScroll": {
        type: "bool", default: false, nix: "mouse.naturalScroll",
        route: "compositor", hypr: "natural_scroll"
    },
    // The app look of programs.orchard.appearance (WhiteSur, the Apple
    // cursor, fonts).
    "appearance.mode": {
        type: "enum", values: ["light", "dark", "auto"], default: "dark", nix: "appearance.mode", route: "theme"
    },
    // Auto is light from `light` until `dark`.
    "appearance.auto.light": { type: "time", default: "07:00", nix: "appearance.auto.light", route: "shell" },
    "appearance.auto.dark": { type: "time", default: "19:00", nix: "appearance.auto.dark", route: "shell" },
    "appearance.accent": {
        type: "enum", values: ["blue", "purple", "pink", "red", "orange", "yellow", "green", "graphite"],
        default: "blue", nix: "appearance.accent", route: "theme"
    },
    "appearance.cursor.style": {
        type: "enum", values: ["black", "white"], default: "black", nix: "appearance.cursor.style",
        route: "theme"
    },
    "appearance.cursor.size": {
        type: "int", min: 16, max: 64, default: 24, nix: "appearance.cursor.size", route: "theme"
    },
    "appearance.fonts.sans": { type: "font", default: "Inter", nix: "appearance.fonts.sans", route: "theme" },
    "appearance.fonts.monospace": {
        type: "font", default: "JetBrainsMono NFM", nix: "appearance.fonts.monospace", route: "theme"
    },
    "appearance.fonts.size": {
        type: "int", min: 8, max: 20, default: 11, nix: "appearance.fonts.size", route: "theme"
    },
    "appearance.buttons": {
        type: "enum", values: ["left", "right"], default: "left", nix: "appearance.buttons", route: "theme"
    },
    // Seconds idle before each step; 0 = never.
    "idle.dimAfter": {
        type: "int", min: 0, max: 86400, never: 0, default: 270, nix: "idle.dimAfter",
        route: "service", service: "idle"
    },
    "idle.lockAfter": {
        type: "int", min: 0, max: 86400, never: 0, default: 300, nix: "idle.lockAfter",
        route: "service", service: "idle"
    },
    "idle.displayOffAfter": {
        type: "int", min: 0, max: 86400, never: 0, default: 305, nix: "idle.displayOffAfter",
        route: "service", service: "idle"
    },
    // Night Shift's schedule is three keys here and one nullable attrset in
    // Nix: `schedule` says whether it is on.
    "nightShift.temperature": {
        type: "int", min: 1000, max: 6500, default: 4000, nix: "nightShift.temperature",
        route: "service", service: "nightshift"
    },
    "nightShift.schedule": {
        type: "bool", default: false, nix: "", group: "nightShift.schedule",
        route: "service", service: "nightshift"
    },
    "nightShift.from": {
        type: "time", default: "22:00", nix: "", group: "nightShift.schedule",
        route: "service", service: "nightshift"
    },
    "nightShift.to": {
        type: "time", default: "07:00", nix: "", group: "nightShift.schedule",
        route: "service", service: "nightshift"
    },
    // Notifications and Focus: the notification server and the Focus service
    // read these. Focus's schedule is a nullable attrset in Nix, like Night
    // Shift's.
    "notifications.banners": { type: "bool", default: true, nix: "notifications.banners", route: "shell" },
    "notifications.bannerSeconds": {
        type: "int", min: 2, max: 30, default: 5, nix: "notifications.bannerSeconds", route: "shell"
    },
    "notifications.muted": { type: "strings", default: [], nix: "notifications.muted", route: "shell" },
    "focus.schedule": { type: "bool", default: false, nix: "", group: "focus.schedule", route: "shell" },
    "focus.from": { type: "time", default: "22:00", nix: "", group: "focus.schedule", route: "shell" },
    "focus.to": { type: "time", default: "07:00", nix: "", group: "focus.schedule", route: "shell" }
};

// orchard-services' subcommands and their arguments' keys.
var SERVICE_ARGS = {
    idle: ["idle.dimAfter", "idle.lockAfter", "idle.displayOffAfter"],
    nightshift: ["nightShift.temperature", "nightShift.from", "nightShift.to"]
};

// orchard-theme's arguments, in order.
var THEME_ARGS = ["appearance.mode", "appearance.cursor.style", "appearance.cursor.size",
                  "appearance.fonts.sans", "appearance.fonts.monospace", "appearance.fonts.size",
                  "appearance.buttons", "appearance.accent"];

function keys() {
    return Object.keys(SCHEMA).sort();
}

// A copy, so callers can't mutate the schema's defaults.
function clone(v) {
    return Array.isArray(v) ? v.slice() : v;
}

function equal(a, b) {
    if (Array.isArray(a) || Array.isArray(b)) {
        if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length)
            return false;
        for (var i = 0; i < a.length; i++)
            if (a[i] !== b[i])
                return false;
        return true;
    }
    return a === b;
}

// `v` normalised for `key`, or undefined when it doesn't fit the key's type.
// Ints are clamped and rounded, as a slider would; string lists drop
// duplicates and empties.
function validate(key, v) {
    var s = SCHEMA[key];
    if (!s)
        return undefined;
    switch (s.type) {
    case "bool":
        return typeof v === "boolean" ? v : undefined;
    case "int":
        if (typeof v !== "number" || !isFinite(v))
            return undefined;
        return Math.round(Math.max(s.min, Math.min(s.max, v)));
    case "number":
        if (typeof v !== "number" || !isFinite(v))
            return undefined;
        return Math.round(Math.max(s.min, Math.min(s.max, v)) * 100) / 100;
    case "enum":
        return s.values.indexOf(v) >= 0 ? v : undefined;
    case "time":
        return typeof v === "string" && /^([01][0-9]|2[0-3]):[0-5][0-9]$/.test(v) ? v : undefined;
    case "font":
        return typeof v === "string" && /^[^"',\\\x00-\x1f\x7f]+$/.test(v) && v.trim() === v ? v : undefined;
    case "strings":
        if (!Array.isArray(v))
            return undefined;
        var out = [];
        for (var i = 0; i < v.length; i++) {
            if (typeof v[i] !== "string")
                return undefined;
            if (v[i] !== "" && out.indexOf(v[i]) < 0)
                out.push(v[i]);
        }
        return out;
    case "wallpaper":
        if (typeof v !== "string")
            return undefined;
        return v === "" || v === "bing" || v.charAt(0) === "/" ? v : undefined;
    }
    return undefined;
}

function parseJson(text) {
    if (!text)
        return null;
    try {
        var d = JSON.parse(text);
        return d && typeof d === "object" && !Array.isArray(d) ? d : null;
    } catch (e) {
        return null;
    }
}

// defaults.json -> {values: {key: v}, locked: [pattern]}. Unknown keys and
// values of the wrong type are ignored.
function parseDefaults(text) {
    var d = parseJson(text);
    var values = {};
    var vals = d && d.values && typeof d.values === "object" ? d.values : {};
    Object.keys(vals).forEach(function (k) {
        var v = validate(k, vals[k]);
        if (v !== undefined)
            values[k] = v;
    });
    var locked = d && Array.isArray(d.locked)
        ? d.locked.filter(function (p) { return typeof p === "string" && p !== ""; }) : [];
    return { values: values, locked: locked };
}

// overrides.json -> {key: {value, over}}; entries that don't fit are dropped.
function parseOverrides(text) {
    var d = parseJson(text);
    var out = {};
    var vals = d && d.values && typeof d.values === "object" ? d.values : {};
    Object.keys(vals).forEach(function (k) {
        var e = vals[k];
        if (!e || typeof e !== "object")
            return;
        var v = validate(k, e.value);
        var over = validate(k, e.over);
        if (v !== undefined && over !== undefined)
            out[k] = { value: v, over: over };
    });
    return out;
}

function serializeOverrides(overrides) {
    var vals = {};
    Object.keys(overrides).sort().forEach(function (k) {
        vals[k] = { value: overrides[k].value, over: overrides[k].over };
    });
    return JSON.stringify({ version: VERSION, values: vals }, null, 2) + "\n";
}

// The default of every key: the first defaults file that sets it (user's,
// then the system's), else the schema's. `layers`: parseDefaults results.
function defaultsOf(layers) {
    var out = {};
    keys().forEach(function (k) {
        var v;
        for (var i = 0; i < layers.length && v === undefined; i++)
            v = layers[i].values[k];
        out[k] = v === undefined ? clone(SCHEMA[k].default) : clone(v);
    });
    return out;
}

// Effective values and the overrides that still apply:
// {values, overrides, dropped: [key]}. An override is dropped when the
// default it replaced (`over`) has changed since (a new Nix value is the
// newer decision), when it equals the default (nothing to override), or when
// the key is locked (`locked`: patterns, see isLocked).
function resolve(defaults, overrides, locked) {
    var values = {};
    var kept = {};
    var dropped = [];
    keys().forEach(function (k) {
        var o = overrides[k];
        if (o && !isLocked(locked, k) && equal(o.over, defaults[k]) && !equal(o.value, defaults[k])) {
            kept[k] = { value: clone(o.value), over: clone(o.over) };
            values[k] = clone(o.value);
        } else {
            if (o)
                dropped.push(k);
            values[k] = clone(defaults[k]);
        }
    });
    Object.keys(overrides).forEach(function (k) {
        if (!SCHEMA[k])
            dropped.push(k);
    });
    return { values: values, overrides: kept, dropped: dropped };
}

// New overrides after setting `key` to `v`: setting the default removes
// the override. Returns null when `v` doesn't fit the key.
function set(overrides, defaults, key, v) {
    var n = validate(key, v);
    if (n === undefined)
        return null;
    var out = {};
    Object.keys(overrides).forEach(function (k) {
        if (k !== key)
            out[k] = overrides[k];
    });
    if (!equal(n, defaults[key]))
        out[key] = { value: n, over: clone(defaults[key]) };
    return out;
}

function reset(overrides, key) {
    var out = {};
    Object.keys(overrides).forEach(function (k) {
        if (k !== key)
            out[k] = overrides[k];
    });
    return out;
}

// Keys matching a `locked` pattern ("dock.*" or an exact key): they ignore
// overrides and can't be set.
function isLocked(locked, key) {
    return (locked || []).some(function (p) {
        return p === key || (p.slice(-2) === ".*" && key.indexOf(p.slice(0, -1)) === 0);
    });
}

// Overrides from the pre-model state files (desktop.json, dock.json), for
// the first run without overrides.json. Their values become overrides of
// the current defaults; ones equal to the default are left out.
function migrate(desktopText, dockText, defaults) {
    var old = {};
    var desk = parseJson(desktopText) || {};
    if (desk.wallpaper !== undefined && desk.wallpaper !== "")
        old["wallpaper"] = desk.wallpaper;
    if (desk.autoBrightness !== undefined)
        old["display.autoBrightness"] = desk.autoBrightness;
    if (desk.autoKeyboard !== undefined)
        old["keyboard.autoBacklight"] = desk.autoKeyboard;
    var dock = parseJson(dockText) || {};
    ["pins", "magnify", "autohide", "iconSize"].forEach(function (f) {
        if (dock[f] !== undefined)
            old["dock." + f] = dock[f];
    });
    var out = {};
    Object.keys(old).forEach(function (k) {
        var next = set(out, defaults, k, old[k]);
        if (next)
            out = next;
    });
    return out;
}

// A Nix value literal.
function nixValue(v) {
    if (typeof v === "boolean" || typeof v === "number")
        return String(v);
    if (Array.isArray(v))
        return "[ " + v.map(nixValue).join(" ") + " ]";
    return JSON.stringify(String(v)).replace(/\$\{/g, "\\${");
}

// The overrides as a `programs.orchard` block; keys without a Nix option are
// listed in a comment. An empty string when nothing is overridden. `values`
// (the effective values) completes the keys that export together, such as
// Night Shift's schedule; without it the overrides' own values are used.
function exportNix(overrides, values) {
    var ks = Object.keys(overrides).filter(function (k) { return SCHEMA[k]; }).sort();
    if (!ks.length)
        return "";
    var vals = {};
    Object.keys(values || {}).forEach(function (k) { vals[k] = values[k]; });
    Object.keys(overrides).forEach(function (k) {
        if (vals[k] === undefined)
            vals[k] = overrides[k].value;
    });
    var lines = [];
    var runtime = [];
    var groups = [];
    ks.forEach(function (k) {
        var s = SCHEMA[k];
        var v = overrides[k].value;
        if (s.group) {
            if (groups.indexOf(s.group) < 0)
                groups.push(s.group);
            return;
        }
        if (!s.nix) {
            runtime.push(k);
            return;
        }
        // "" = whatever is configured: nothing to write.
        if (s.type === "wallpaper" && v === "")
            return;
        // The wallpaper's "bing" is the option's null (picture of the day).
        var lit = s.type === "wallpaper" && v === "bing" || s.never !== undefined && v === s.never
            ? "null" : nixValue(v);
        lines.push("  " + s.nix + " = " + lit + ";");
    });
    // A group is one nullable attrset: `<group>` says whether it is on, and
    // its `.from` and `.to` siblings are the times.
    groups.forEach(function (g) {
        var d = defaultsOf([]);
        var base = g.replace(/\.schedule$/, "");
        var get = function (k) { return vals[k] !== undefined ? vals[k] : d[k]; };
        lines.push("  " + g + " = " + (get(g)
            ? "{ from = " + nixValue(get(base + ".from")) + "; to = " + nixValue(get(base + ".to")) + "; }"
            : "null") + ";");
    });
    var out = "programs.orchard = {\n" + lines.join("\n") + (lines.length ? "\n" : "") + "};\n";
    if (runtime.length)
        out += "# Not in Nix (runtime only): " + runtime.join(", ") + "\n";
    return out;
}

// The calls (lib/hypr.js) that make the compositor match `values`: one
// ["set_input", option, value] per compositor key, or only `key`'s.
function compositorCalls(values, key) {
    return keys().filter(function (k) {
        return SCHEMA[k].route === "compositor" && (key === undefined || k === key);
    }).map(function (k) {
        return ["set_input", SCHEMA[k].hypr, values[k]];
    });
}

// orchard-theme's command line for `values`: the theme keys as strings, in
// THEME_ARGS order, with the mode as `dark` resolved it (Auto's current
// light or dark).
function themeArgs(values, dark) {
    return THEME_ARGS.map(function (k) {
        return k === "appearance.mode" ? (dark ? "dark" : "light") : String(values[k]);
    });
}

// orchard-services' command lines for `values`: [service, args...] for each
// service, or only the one `key` belongs to. Night Shift without its
// schedule passes "-" for both times.
function serviceCalls(values, key) {
    return Object.keys(SERVICE_ARGS).filter(function (name) {
        return key === undefined || SCHEMA[key] && SCHEMA[key].service === name;
    }).map(function (name) {
        var args = SERVICE_ARGS[name].map(function (k) { return String(values[k]); });
        if (name === "nightshift" && !values["nightShift.schedule"])
            args[1] = args[2] = "-";
        return [name].concat(args);
    });
}
