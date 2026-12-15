pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../lib/datetime.js" as D
import "../lib/format.js" as Format

// The menu-bar clock. System Settings > Date & Time picks what it shows
// (preferences keys clock.*); the seconds option makes it tick every second.
Text {
    id: root

    property var prefs: null
    readonly property var opts: D.clockOptions(root.prefs ? root.prefs.values : null)

    SystemClock {
        id: clock
        precision: root.opts.seconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    text: Format.clockString(clock.date, root.opts)
    color: Tokens.textPrimary
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.barFontSize
}
