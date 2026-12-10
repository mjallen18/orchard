pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../controlcentre"

// Sleep / Restart / Shut Down for the login screen: round glass buttons with a
// label below. logind's polkit policy lets the active local session do all
// three without a password, so plain systemctl is enough.
Row {
    id: root

    property color fill: Tokens.ccCardFill

    spacing: Tokens.lockAvatarSize / 2

    readonly property var actions: [
        {
            glyph: "☾",
            label: "Sleep",
            command: ["systemctl", "suspend"]
        },
        {
            glyph: "↻",
            label: "Restart",
            command: ["systemctl", "reboot"]
        },
        {
            glyph: "⏻",
            label: "Shut Down",
            command: ["systemctl", "poweroff"]
        }
    ]

    Repeater {
        model: root.actions

        Column {
            id: entry
            required property var modelData

            spacing: Tokens.lockMessageGap

            GlassModule {
                id: disc
                anchors.horizontalCenter: parent.horizontalCenter
                width: Tokens.lockPowerButtonSize
                height: width
                color: root.fill
                opacity: area.pressed ? 0.6 : 1

                Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: entry.modelData.glyph
                    color: Tokens.textPrimary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Math.round(Tokens.lockPowerButtonSize * Tokens.lockMonogramRatio)
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(entry.modelData.command)
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                textFormat: Text.PlainText
                text: entry.modelData.label
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.lockMessageFont
            }
        }
    }
}
