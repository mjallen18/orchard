import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../lib/caffeine.js" as C

// Caffeine: keeps the screen from dimming, locking or sleeping. On while
// switched on by hand, or while a window of one of Machine.caffeineApps is
// open. Held as a logind "idle" inhibitor, which hypridle honours (the same
// as a video player's); it dies with the shell, so a crash cannot leave the
// machine awake. Not persisted: it starts off after a restart.
Item {
    id: root

    // services/Windows.qml, for the app trigger.
    property var windows: null

    property bool manual: false
    readonly property string app: root.windows ? C.triggerApp(root.windows.windows, Machine.caffeineApps) : ""
    readonly property bool on: root.manual || root.app !== ""
    readonly property string subtitle: C.subtitle(root.manual, root.app)

    visible: false

    function toggle() {
        // Clicking while an app holds it on pins it on by hand, so it stays
        // on after the app closes; click again to release.
        root.manual = !root.manual;
    }

    Process {
        command: ["systemd-inhibit", "--what=idle", "--who=Orchard", "--why=Caffeine", "--mode=block", "sleep", "infinity"]
        running: root.on
    }
}
