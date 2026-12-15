import QtQuick
import Quickshell
import ".."
import "../lib/wallpaper.js" as W

// Right-click menu of the desktop: a MenuSurface opened at the pointer.
MenuSurface {
    id: root

    model: W.desktopMenuModel()

    // `x`, `y`: the pointer, in the screen's coordinates.
    function showAt(x, y) {
        if (root.open) {
            root.open = false;
            return;
        }
        // qmllint disable missing-property
        var sw = root.screen ? root.screen.width : x;
        var sh = root.screen ? root.screen.height : y;
        // qmllint enable missing-property
        // The surface is taller than the panel by the slide distance.
        var o = W.menuOrigin(x, y, root.implicitWidth, root.implicitHeight - Tokens.menuSlide, sw, sh);
        root.anchorX = o.x;
        root.topMargin = o.y;
        root.toggle();
    }

    onActivated: action => {
        if (action === "wallpaper")
            Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", "desktop"]);
        else if (action === "desktop-folder")
            // The XDG Desktop folder (user-dirs.dirs is shell syntax by spec).
            Quickshell.execDetached(["sh", "-c", ". \"${XDG_CONFIG_HOME:-$HOME/.config}/user-dirs.dirs\" 2>/dev/null; exec gio open \"${XDG_DESKTOP_DIR:-$HOME/Desktop}\""]);
    }
}
