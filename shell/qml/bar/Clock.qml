pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../lib/format.js" as Format

Text {
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    text: Format.clockString(clock.date)
    color: Tokens.textPrimary
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.barFontSize
}
