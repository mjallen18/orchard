import QtQuick
import ".."
import "../lib/lock.js" as L

// Date line over a large bold time, as on the macOS lock screen. Re-reads the
// clock on a timer aligned to the next minute boundary.
Column {
    id: root

    property date now: new Date()

    spacing: 0

    Timer {
        running: true
        repeat: true
        triggeredOnStart: false
        // Short tick: the timer does not advance during suspend, so a wake is
        // corrected within a second. Only a changed minute reassigns `now`.
        interval: 1000
        onTriggered: {
            var d = new Date();
            if (Math.floor(d.getTime() / 60000) !== Math.floor(root.now.getTime() / 60000))
                root.now = d;
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: L.dateLine(root.now)
        color: Tokens.lockClockTint
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.lockDateFont
        font.weight: Font.DemiBold
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: L.timeText(root.now)
        color: Tokens.lockClockTint
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.lockTimeFont
        font.weight: Font.Bold
    }
}
