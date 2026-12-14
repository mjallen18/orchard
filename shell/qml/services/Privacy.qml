import QtQuick
import Quickshell.Services.Pipewire
import "../lib/privacy.js" as P

// Which capture devices apps hold open, from PipeWire's links: the menu
// bar's orange (microphone), green (camera) and purple (screen) dots.
// Cameras that apps open directly through /dev/video* bypass PipeWire and
// don't show.
Item {
    id: root

    visible: false

    // qmllint disable missing-property
    readonly property var usage: P.inUse(Pipewire.linkGroups.values.map(g => ({
        source: !g.source ? "other"
            : g.source.type === PwNodeType.AudioSource ? "audio-source"
            : g.source.type === PwNodeType.VideoSource ? "video-source" : "other",
        sourceName: g.source ? g.source.name : "",
        targetIsStream: g.target ? g.target.isStream : false
    })))
    // qmllint enable missing-property
    readonly property bool mic: root.usage.mic
    readonly property bool camera: root.usage.camera
    readonly property bool screen: root.usage.screen
    readonly property bool any: root.mic || root.camera || root.screen
}
