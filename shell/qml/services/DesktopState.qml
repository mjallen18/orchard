import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/wallpaper.js" as W

// Desktop preferences set in System Settings (the wallpaper choice, automatic
// brightness and its learned offset, the keyboard backlight in low light), kept in
// ~/.local/state/orchard/desktop.json. They override the Nix configuration;
// the file is only written by the setters.
Item {
    id: root

    // "" = follow the Nix configuration, "bing", or an image path.
    property string wallpaper: ""
    property bool autoBrightness: false
    property real brightnessOffset: 0
    // Keyboard backlight in low light (services/KeyboardBacklight) and the
    // level it lights the keys at, learned from manual changes.
    property bool autoKeyboard: false
    property real keyboardLevel: 0.5

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/orchard"
    property string _pending: ""
    property bool _dirty: false

    visible: false

    function setWallpaper(w) {
        root.wallpaper = W.parseDesktopState(JSON.stringify({ wallpaper: w })).wallpaper;
        root._save();
    }

    function setAutoBrightness(b) {
        root.autoBrightness = b;
        root._save();
    }

    function setBrightnessOffset(v) {
        root.brightnessOffset = W.parseDesktopState(JSON.stringify({ brightnessOffset: v })).brightnessOffset;
        root._save();
    }

    function setAutoKeyboard(b) {
        root.autoKeyboard = b;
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
            wallpaper: root.wallpaper,
            autoBrightness: root.autoBrightness,
            brightnessOffset: root.brightnessOffset,
            autoKeyboard: root.autoKeyboard,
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
        // Tiny file: read before the wallpaper first decides what to show.
        blockLoading: true
        atomicWrites: true
        watchChanges: true
        onFileChanged: file.reload()
        onSaved: root._dirty = false
        onLoaded: {
            if (root._dirty)
                return;
            var s = W.parseDesktopState(root._current());
            root.wallpaper = s.wallpaper;
            root.autoBrightness = s.autoBrightness;
            root.brightnessOffset = s.brightnessOffset;
            root.autoKeyboard = s.autoKeyboard;
            root.keyboardLevel = s.keyboardLevel;
        }
    }
}
