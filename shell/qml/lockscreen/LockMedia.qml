pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Mpris
import ".."
import "../controlcentre"

// Compact Now Playing card, shown only while a player is Playing or Paused.
GlassModule {
    id: root

    property var playerList: []
    // First Playing player, else the first Paused one.
    readonly property var player: {
        var paused = null;
        for (var i = 0; i < root.playerList.length; i++) {
            var p = root.playerList[i];
            if (p.playbackState === MprisPlaybackState.Playing)
                return p;
            if (paused === null && p.playbackState === MprisPlaybackState.Paused)
                paused = p;
        }
        return paused;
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
    // Re-pick when a player starts, pauses or stops.
    Instantiator {
        model: Mpris.players
        delegate: QtObject {
            required property var modelData
            readonly property int s: modelData.playbackState
            onSChanged: root.refresh()
        }
    }

    visible: root.player !== null
    width: Tokens.lockRowWidth
    height: visible ? Tokens.lockMediaHeight : 0
    radius: Tokens.lockRowRadius

    Rectangle {
        id: art
        anchors.left: parent.left
        anchors.leftMargin: Tokens.lockRowPadding
        anchors.verticalCenter: parent.verticalCenter
        width: Tokens.lockMediaArtSize
        height: width
        radius: Tokens.ccArtRadius
        color: Tokens.ccIconOffFill
        clip: true

        Image {
            anchors.fill: parent
            source: root.player ? root.player.trackArtUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    Column {
        anchors.left: art.right
        anchors.leftMargin: Tokens.lockRowPadding
        anchors.right: controls.left
        anchors.rightMargin: Tokens.lockRowPadding
        anchors.verticalCenter: parent.verticalCenter

        Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.player ? root.player.trackTitle : ""
            elide: Text.ElideRight
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.panelFontSize
            font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.player ? root.player.trackArtist : ""
            elide: Text.ElideRight
            color: Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.ccTileSubtitleSize
        }
    }

    Row {
        id: controls
        anchors.right: parent.right
        anchors.rightMargin: Tokens.lockRowPadding
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        // Text-presentation geometric shapes (the U+23E9 transport characters
        // render as colour emoji).
        Repeater {
            model: [
                {glyph: "◀◀", can: root.player ? root.player.canGoPrevious : false, act: 0},
                {glyph: root.player && root.player.isPlaying ? "❚❚" : "▶", can: root.player ? root.player.canTogglePlaying : false, act: 1},
                {glyph: "▶▶", can: root.player ? root.player.canGoNext : false, act: 2}
            ]
            delegate: Text {
                id: btn
                required property var modelData
                text: btn.modelData.glyph
                opacity: btn.modelData.can ? 1 : 0.35
                color: Tokens.textPrimary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.ccTransportSize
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
