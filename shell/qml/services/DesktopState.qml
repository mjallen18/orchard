import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/wallpaper.js" as W

// Desktop settings. The choices (wallpaper, automatic brightness, the
// keyboard backlight in low light) are Preferences keys; what automatic
// brightness learns from manual changes (its offset, the keyboard level)
// is state, kept in ~/.local/state/orchard/desktop.json and only written
// by the setters.
Item {
    id: root

    property var prefs: null

    // "" = follow the Nix configuration, "bing", or an image path.
    readonly property string wallpaper: root.prefs ? root.prefs.values["wallpaper"] : ""
    // Chosen in System Settings rather than configured.
    readonly property bool wallpaperChosen: root.prefs ? root.prefs.overrides["wallpaper"] !== undefined : false
    readonly property bool autoBrightness: root.prefs ? root.prefs.values["display.autoBrightness"] : false
    readonly property bool autoKeyboard: root.prefs ? root.prefs.values["keyboard.autoBacklight"] : false
    property real brightnessOffset: 0
    // The level the keyboard backlight lights the keys at in low light
    // (services/KeyboardBacklight), learned from manual changes.
    property real keyboardLevel: 0.5

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/orchard"
    property string _pending: ""
    property bool _dirty: false

    visible: false

    function setWallpaper(w) {
        root.prefs.set("wallpaper", w);
    }

    // Back to the configured wallpaper.
    function resetWallpaper() {
        root.prefs.reset("wallpaper");
    }

    function setAutoBrightness(b) {
        root.prefs.set("display.autoBrightness", b);
    }

    function setAutoKeyboard(b) {
        root.prefs.set("keyboard.autoBacklight", b);
    }

    function setBrightnessOffset(v) {
        root.brightnessOffset = W.parseDesktopState(JSON.stringify({ brightnessOffset: v })).brightnessOffset;
        root._save();
    }

    function setKeyboardLevel(v) {
        root.keyboardLevel = W.parseDesktopState(JSON.stringify({ keyboardLevel: v })).keyboardLevel;
        root._save();
    }

    // FileView.text() throws while the file doesn't exist (first run).
    function _current() {
        try {
            return file.text();
        } catch (e) {
            return "";
        }
    }

    function _save() {
        var text = W.serializeDesktopState({
            brightnessOffset: root.brightnessOffset,
            keyboardLevel: root.keyboardLevel
        });
        if (!root._dirty && text === root._current())
            return;
        root._dirty = true;
        root._pending = text;
        if (!mkdir.running)
            mkdir.running = true;
    }

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.dir]
        onExited: file.setText(root._pending)
    }

    FileView {
        id: file
        path: root.dir + "/desktop.json"
        printErrors: false
        blockLoading: true
        atomicWrites: true
        watchChanges: true
        onFileChanged: file.reload()
        onSaved: root._dirty = false
        onLoaded: {
            if (root._dirty)
                return;
            var s = W.parseDesktopState(root._current());
            root.brightnessOffset = s.brightnessOffset;
            root.keyboardLevel = s.keyboardLevel;
        }
    }
}
