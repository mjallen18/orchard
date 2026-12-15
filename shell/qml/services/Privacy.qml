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
    // Node properties (the app's name) only fill in while the node is bound.
    PwObjectTracker {
        objects: Pipewire.linkGroups.values.map(g => g.target).filter(n => n)
    }
    function appName(node) {
        if (!node)
            return "";
        const p = node.properties || {};
        return p["application.name"] || node.nickname || node.description || node.name || "";
    }
    readonly property var links: Pipewire.linkGroups.values.map(g => ({
        source: !g.source ? "other"
            : g.source.type === PwNodeType.AudioSource ? "audio-source"
            : g.source.type === PwNodeType.VideoSource ? "video-source" : "other",
        sourceName: g.source ? g.source.name : "",
        targetIsStream: g.target ? g.target.isStream : false,
        targetName: root.appName(g.target)
    }))
    // qmllint enable missing-property
    readonly property var usage: P.inUse(root.links)
    // { mic, camera, screen }: null while idle, else the apps' names.
    readonly property var apps: P.apps(root.links)
    // One line per active device for the bar's tooltip.
    readonly property string summary: P.summary(root.apps)
    readonly property bool mic: root.usage.mic
    readonly property bool camera: root.usage.camera
    readonly property bool screen: root.usage.screen
    readonly property bool any: root.mic || root.camera || root.screen
}
