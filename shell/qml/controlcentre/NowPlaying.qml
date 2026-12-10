pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import ".."
import "../lib/services.js" as S

// Now Playing: the first playing MPRIS player, else the most recent one.
// A square two-by-two module, as on macOS 26.
GlassModule {
    id: root

    property var playerList: []
    readonly property var player: {
        var i = S.pickPlayer(root.playerList.map(p => p.isPlaying));
        return i < 0 ? null : root.playerList[i];
    }

    function refresh() {
        // qmllint disable missing-property
        root.playerList = Mpris.players.values.slice();
        // qmllint enable missing-property
    }

    Component.onCompleted: refresh()
    Connections {
        target: Mpris.players
        function onValuesChanged() { root.refresh(); }
    }
    // Re-pick when a player starts/stops (isPlaying is not part of the list).
    Instantiator {
        model: Mpris.players
        delegate: QtObject {
            required property var modelData
            readonly property bool p: modelData.isPlaying
            onPChanged: root.refresh()
        }
    }

    // Always shown, like macOS: "Not Playing" when there is no player.
    width: Tokens.ccCell * 2 + Tokens.ccGap
    height: width
    radius: Tokens.ccModuleRadius

    Rectangle {
        id: art
        x: Tokens.ccPadding
        y: Tokens.ccPadding
        width: Tokens.ccArtSize
        height: width
        radius: Tokens.ccArtRadius
        color: Tokens.ccIconOffFill
        clip: true

        Text {
            anchors.centerIn: parent
            visible: artImage.status !== Image.Ready
            text: "\u266B"
            color: Tokens.textSecondary
            font.pixelSize: 22
        }
        Image {
            id: artImage
            anchors.fill: parent
            source: root.player ? root.player.trackArtUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    Column {
        x: Tokens.ccPadding
        anchors.top: art.bottom
        anchors.topMargin: 8
        width: parent.width - Tokens.ccPadding * 2

        Text {
            width: parent.width
            text: root.player ? root.player.trackTitle : "Not Playing"
            elide: Text.ElideRight
            color: root.player ? Tokens.textPrimary : Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.panelFontSize
            font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            visible: root.player !== null
            text: root.player ? root.player.trackArtist : ""
            elide: Text.ElideRight
            color: Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.ccTileSubtitleSize
        }
    }

    Row {
        id: controls
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.ccPadding - 4
        spacing: 18

        // Text-presentation geometric shapes: the U+23E9-23F8 transport
        // characters render as colour emoji.
        Repeater {
            model: [
                {glyph: "\u25C0\u25C0", can: root.player ? root.player.canGoPrevious : false, act: 0},
                {glyph: root.player && root.player.isPlaying ? "\u275A\u275A" : "\u25B6", can: root.player ? root.player.canTogglePlaying : false, act: 1},
                {glyph: "\u25B6\u25B6", can: root.player ? root.player.canGoNext : false, act: 2}
            ]
            delegate: Text {
                id: btn
                required property var modelData
                text: btn.modelData.glyph
                opacity: btn.modelData.can ? 1 : 0.35
                color: Tokens.textPrimary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.ccTransportSize
                // Pair the triangles into one rewind/forward glyph.
                font.letterSpacing: -4

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    enabled: btn.modelData.can
                    onClicked: {
                        if (!root.player)
                            return;
                        if (btn.modelData.act === 0)
                            root.player.previous();
                        else if (btn.modelData.act === 1)
                            root.player.togglePlaying();
                        else
                            root.player.next();
                    }
                }
            }
        }
    }
}
