.pragma library

// Classes whose generic "last dot segment, first letter upper-cased" name is wrong.
var NAMES = {
    // The shell's own System Settings window (settings/SettingsWindow.qml).
    "org.quickshell": "System Settings",
    "code": "Visual Studio Code",
    "chromium-browser": "Chromium"
};

function displayName(appClass) {
    if (!appClass)
        return "Desktop";
    if (NAMES[appClass] !== undefined)
        return NAMES[appClass];
    var seg = appClass.split(".").pop();
    return seg.charAt(0).toUpperCase() + seg.slice(1);
}

// App menu for the focused window: [] when there is none (the bar then shows
// "Desktop" and the menu does not open). No "About" entry: no data source.
function appMenuModel(appClass, appTitle) {
    if (!appClass)
        return [];
    var name = displayName(appClass);
    return [
        { label: "Hide " + name, action: "hide", separator: false },
        { label: "Hide Others", action: "hideOthers", separator: false },
        { label: "", action: null, separator: true },
        { label: "Quit " + name, action: "quit", separator: false }
    ];
}

// Lua for `hyprctl eval` (Hyprland 0.57 is Lua-configured). Returns null for
// an unknown action or a class name that is not a plain identifier, so
// nothing untrusted is ever spliced into the Lua source.
function actionLua(action, appClass) {
    if (!appClass || !/^[A-Za-z0-9_.+\-]+$/.test(appClass))
        return null;
    var cls = '"' + appClass + '"';
    var each = "for _, w in ipairs(hl.get_windows({})) do if w.class %OP% " + cls + " then %BODY% end end";
    var hide = 'hl.dispatch(hl.dsp.window.move({ workspace = "special:hidden", follow = false, window = w }))';
    if (action === "hide")
        return each.replace("%OP%", "==").replace("%BODY%", hide);
    if (action === "hideOthers")
        return each.replace("%OP%", "~=").replace("%BODY%", hide);
    if (action === "quit")
        return each.replace("%OP%", "==").replace("%BODY%", "hl.dispatch(hl.dsp.window.close({ window = w }))");
    return null;
}
