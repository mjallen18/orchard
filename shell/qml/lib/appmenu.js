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

// Window-action calls (lib/hypr.js) for a menu action on an app's
// windows; [] for an unknown action.
function actionCalls(action, appClass) {
    var fn = { hide: "hide", hideOthers: "hide_others", quit: "quit" }[action];
    return fn ? [[fn, appClass]] : [];
}
