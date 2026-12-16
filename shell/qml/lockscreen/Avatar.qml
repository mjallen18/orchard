import QtQuick
import Quickshell.Widgets
import ".."
import "../controlcentre"
import "../lib/lock.js" as L

// The user's picture (or, when there is none, a monogram) in a disc, with
// their name below it.
Column {
    id: root

    property string name: ""
    // Picture to show in the disc; the monogram stays when it doesn't load.
    property url source: ""
    property color fill: Tokens.ccCardFill

    spacing: Tokens.lockAvatarGap

    GlassModule {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Tokens.lockAvatarSize
        height: width
        color: root.fill

        Text {
            anchors.centerIn: parent
            visible: picture.status !== Image.Ready
            textFormat: Text.PlainText
            text: L.monogram(root.name)
            color: Tokens.lockInk
            font.family: Tokens.fontFamily
            font.pixelSize: Math.round(Tokens.lockAvatarSize * Tokens.lockMonogramRatio)
            font.weight: Font.DemiBold
        }

        ClippingRectangle {
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            visible: picture.status === Image.Ready

            Image {
                id: picture
                anchors.fill: parent
                source: root.source
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: width * 2
                sourceSize.height: height * 2
                asynchronous: true
                cache: false
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: root.name
        color: Tokens.lockInk
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.lockNameFont
        font.weight: Font.DemiBold
    }
}
