.pragma library

// Lua for the `orchard` window actions in hypr/base.lua, run through
// Quickshell's Hyprland.dispatch: Hyprland 0.57 runs `hl.dispatch(<code>)`,
// and hl.dispatch calls a Lua function. A list of calls becomes one
// function, because separate dispatch requests can arrive out of order.
// No QML types, so it is unit-tested.

// Argument kinds of each action.
var ACTIONS = {
    focus: ["window"],
    move: ["window", "workspace"],
    restore: ["window", "workspace"],
    park: ["window", "where"],
    hide: ["class"],
    hide_others: ["class"],
    quit: ["class"],
    terminate: ["class"],
    kill: ["class"],
    workspace: ["workspace"],
    set_input: ["inputOption", "inputValue"]
};

// Input options the shell may set (Preferences' compositor keys);
// orchard.set_input in hypr/base.lua accepts the same list.
var INPUT_OPTIONS = ["repeat_rate", "repeat_delay", "sensitivity", "natural_scroll",
                     "touchpad.natural_scroll", "touchpad.tap_to_click"];

// A Lua string literal. Quotes, backslashes and control characters become
// decimal escapes, so no text can end the literal.
function luaString(s) {
    return '"' + String(s).replace(/[\\"\x00-\x1f\x7f]/g, function (c) {
        return "\\" + ("00" + c.charCodeAt(0)).slice(-3);
    }) + '"';
}

// One argument as Lua, or null when it is not of its kind.
function arg(kind, v) {
    switch (kind) {
    case "window":
        // A window address from Hyprland, or a title selector.
        if (typeof v === "string" && /^0x[0-9a-fA-F]+$/.test(v))
            return luaString("address:" + v);
        if (typeof v === "string" && v.indexOf("title:") === 0)
            return luaString(v);
        return null;
    case "workspace":
        if (typeof v === "number" && Math.floor(v) === v)
            return String(v);
        return typeof v === "string" && /^[A-Za-z0-9_:\-]+$/.test(v) ? luaString(v) : null;
    case "where":
        return v === "minimized" || v === "hidden" ? luaString(v) : null;
    case "class":
        return typeof v === "string" && v !== "" ? luaString(v) : null;
    case "inputOption":
        return INPUT_OPTIONS.indexOf(v) >= 0 ? luaString(v) : null;
    case "inputValue":
        if (typeof v === "boolean")
            return v ? "true" : "false";
        return typeof v === "number" && isFinite(v) ? String(v) : null;
    }
    return null;
}

// One call ["restore", "0x1a", 2] -> 'orchard.restore("address:0x1a", 2)',
// or "" when the action is unknown or an argument is not of its kind.
function call(c) {
    var kinds = c && ACTIONS[c[0]];
    if (!kinds || c.length !== kinds.length + 1)
        return "";
    var args = [];
    for (var i = 0; i < kinds.length; i++) {
        var a = arg(kinds[i], c[i + 1]);
        if (a === null)
            return "";
        args.push(a);
    }
    return "orchard." + c[0] + "(" + args.join(", ") + ")";
}

// Calls -> "function() ... end" for Hyprland.dispatch; invalid calls are
// left out, and "" means there is nothing to run.
function code(calls) {
    var body = (calls || []).map(call).filter(function (s) { return s !== ""; });
    return body.length ? "function() " + body.join(" ") + " end" : "";
}
