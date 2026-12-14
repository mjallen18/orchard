import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/prefs.js" as P

// User settings (docs/settings-model.md). defaults.json, from home-manager
// or written by hand, sets the defaults; System Settings writes overrides
// to overrides.json; lib/prefs.js resolves them. Every process (the shell,
// the lock screen) watches the files, so they agree.
Item {
    id: root

    // key -> effective value. Replaced (never mutated) on every change, so
    // bindings on `values[key]` update.
    property var values: P.defaultsOf([])
    // key -> {value, over}: what System Settings changed.
    property var overrides: ({})
    property var locked: []
    // The lock screen only reads: one writer, the shell.
    property bool writable: true

    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/orchard"
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/orchard"

    // A key's effective value changed.
    signal settingChanged(string key)

    property string _pending: ""
    // A write is pending; a load must not overwrite the value being saved.
    property bool _dirty: false
    property var _defaults: P.defaultsOf([])

    visible: false

    function value(key) {
        return root.values[key];
    }

    function isOverridden(key) {
        return root.overrides[key] !== undefined;
    }

    function isLocked(key) {
        return P.isLocked(root.locked, key);
    }

    // False when `v` doesn't fit the key (it is not stored).
    function set(key, v) {
        if (root.isLocked(key))
            return false;
        var o = P.set(root.overrides, root._defaults, key, v);
        if (o === null)
            return false;
        root._apply(o, true);
        return true;
    }

    function reset(key) {
        if (!root.isLocked(key))
            root._apply(P.reset(root.overrides, key), true);
    }

    function exportNix() {
        return P.exportNix(root.overrides, root.values);
    }

    // "Export to Nix": the overrides as Nix, saved to overrides.nix and
    // copied. Returns the file's path, or "" when nothing is overridden.
    function saveExport() {
        var text = root.exportNix();
        if (text === "" || !root.writable)
            return "";
        exportFile.setText(text);
        Quickshell.execDetached(["wl-copy", text]);
        return exportFile.path;
    }

    // FileView.text() throws while the file doesn't exist.
    function _text(view) {
        try {
            return view.text();
        } catch (e) {
            return "";
        }
    }

    function _reload() {
        root._defaults = P.defaultsOf([P.parseDefaults(root._text(userDefaults)),
                                       P.parseDefaults(root._text(systemDefaults))]);
        root.locked = P.parseDefaults(root._text(userDefaults)).locked
            .concat(P.parseDefaults(root._text(systemDefaults)).locked);
        if (root._dirty)
            return;
        var text = root._text(overridesFile);
        var o = P.parseOverrides(text);
        var migrated = false;
        // First run with the settings model: take over the old files.
        if (text === "" && root.writable) {
            o = P.migrate(root._text(oldDesktop), root._text(oldDock), root._defaults);
            migrated = Object.keys(o).length > 0;
        }
        var r = P.resolve(root._defaults, o, root.locked);
        // Stale overrides (their default changed) are dropped from the file.
        root._apply(r.overrides, root.writable && (migrated || r.dropped.length > 0));
    }

    function _apply(overrides, save) {
        var r = P.resolve(root._defaults, overrides, root.locked);
        var old = root.values;
        root.overrides = r.overrides;
        root.values = r.values;
        P.keys().forEach(function (k) {
            if (!P.equal(old[k], r.values[k]))
                root.settingChanged(k);
        });
        if (save && root.writable)
            root._save();
    }

    function _save() {
        var text = P.serializeOverrides(root.overrides);
        // Already what is on disk: nothing to write (an identical setText
        // never emits saved, which would leave _dirty stuck).
        if (!root._dirty && text === root._text(overridesFile))
            return;
        root._dirty = true;
        root._pending = text;
        // Writes are queued behind mkdir so the first one finds the directory.
        if (!mkdir.running)
            mkdir.running = true;
    }

    Component.onCompleted: root._reload()

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.configDir]
        onExited: overridesFile.setText(root._pending)
    }

    // watchChanges follows a symlink to its target, so a defaults.json that is
    // swapped for another file (a home-manager switch repoints its store
    // link) raises no event. Look again now and then; both files are tiny.
    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: {
            userDefaults.reload();
            systemDefaults.reload();
        }
    }

    FileView {
        id: userDefaults
        path: root.configDir + "/defaults.json"
        printErrors: false
        // Tiny files, read before the first frame decides what to show.
        blockLoading: true
        watchChanges: true
        onFileChanged: userDefaults.reload()
        onLoaded: root._reload()
    }

    FileView {
        id: systemDefaults
        path: "/etc/xdg/orchard/defaults.json"
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: systemDefaults.reload()
        onLoaded: root._reload()
    }

    FileView {
        id: overridesFile
        path: root.configDir + "/overrides.json"
        printErrors: false
        blockLoading: true
        atomicWrites: true
        watchChanges: true
        onFileChanged: overridesFile.reload()
        onSaved: root._dirty = false
        onLoaded: root._reload()
    }

    FileView {
        id: exportFile
        path: root.configDir + "/overrides.nix"
        printErrors: false
        atomicWrites: true
    }

    // The files before the settings model, read once for the migration.
    FileView {
        id: oldDesktop
        path: root.stateDir + "/desktop.json"
        printErrors: false
        blockLoading: true
    }

    FileView {
        id: oldDock
        path: root.stateDir + "/dock.json"
        printErrors: false
        blockLoading: true
    }
}
