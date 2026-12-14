.pragma library

// Pure logic of the settings model (docs/settings-model.md): the schema,
// resolving defaults.json + overrides.json, setting and resetting keys,
// migrating the old state files, and the Nix export. No QML types, so it is
// unit-tested.

var VERSION = 1;

// key -> {type, default, nix (option under programs.orchard, "" = none),
// route}. `type`: "bool", "int" (+ min/max), "number" (+ min/max, two
// decimals), "strings" (unique non-empty strings) or "wallpaper" ("" =
// the configured one, "bing", or an absolute path). Route "compositor"
// keys carry `hypr`, the input option orchard.set_input (hypr/base.lua)
// sets. The home-manager options mirror these defaults; the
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
    }
};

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
// newer decision), or when it equals the default (nothing to override).
function resolve(defaults, overrides) {
    var values = {};
    var kept = {};
    var dropped = [];
    keys().forEach(function (k) {
        var o = overrides[k];
        if (o && equal(o.over, defaults[k]) && !equal(o.value, defaults[k])) {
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

// Keys matching a `locked` pattern ("dock.*" or an exact key). Reserved:
// nothing enforces locks yet.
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
// listed in a comment. An empty string when nothing is overridden.
function exportNix(overrides) {
    var ks = Object.keys(overrides).filter(function (k) { return SCHEMA[k]; }).sort();
    if (!ks.length)
        return "";
    var lines = [];
    var runtime = [];
    ks.forEach(function (k) {
        var s = SCHEMA[k];
        var v = overrides[k].value;
        if (!s.nix) {
            runtime.push(k);
            return;
        }
        // "" = whatever is configured: nothing to write.
        if (s.type === "wallpaper" && v === "")
            return;
        // The wallpaper's "bing" is the option's null (picture of the day).
        var lit = s.type === "wallpaper" && v === "bing" ? "null" : nixValue(v);
        lines.push("  " + s.nix + " = " + lit + ";");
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
