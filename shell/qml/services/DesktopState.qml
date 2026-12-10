import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/wallpaper.js" as W

// Desktop preferences set in System Settings (the wallpaper choice), kept in
// ~/.local/state/orchard/desktop.json. They override the Nix configuration
// until reset; the file is only written by the setter.
Item {
    id: root

    // "" = follow the Nix configuration, "bing", or an image path.
    property string wallpaper: ""

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/orchard"
    property string _pending: ""
    property bool _dirty: false

    visible: false

    function setWallpaper(w) {
        root.wallpaper = W.parseDesktopState(JSON.stringify({ wallpaper: w })).wallpaper;
        var text = W.serializeDesktopState({ wallpaper: root.wallpaper });
        if (!root._dirty && text === file.text())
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
            root.wallpaper = W.parseDesktopState(file.text()).wallpaper;
        }
    }
}
