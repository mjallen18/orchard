import QtQuick
import ".."
import "../controlcentre"
import "../lib/lock.js" as L

// Monogram disc with the user's name below it.
Column {
    id: root

    property string name: ""
    property color fill: Tokens.ccCardFill

    spacing: Tokens.lockAvatarGap

    GlassModule {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Tokens.lockAvatarSize
        height: width
        color: root.fill

        Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: L.monogram(root.name)
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Math.round(Tokens.lockAvatarSize * Tokens.lockMonogramRatio)
            font.weight: Font.DemiBold
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: root.name
        color: Tokens.textPrimary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.lockNameFont
        font.weight: Font.DemiBold
    }
}
