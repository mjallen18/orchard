.pragma library

// Caffeine's automatic trigger: the first open window whose class is in
// `apps` (case-insensitive, like Hyprland's own class rules), or "" if none.
function triggerApp(windows, apps) {
    if (!apps || apps.length === 0)
        return "";
    var want = {};
    for (var i = 0; i < apps.length; i++)
        want[String(apps[i]).toLowerCase()] = true;
    for (var j = 0; j < windows.length; j++) {
        var id = String(windows[j].appId || "");
        if (want[id.toLowerCase()])
            return id;
    }
    return "";
}

// Control Centre subtitle: the app holding the screen awake, if any. A
// manual switch-on wins, because closing the app must not switch it off.
function subtitle(manual, app) {
    return manual || app === "" ? "" : app;
}
