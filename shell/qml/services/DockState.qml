import QtQuick
import "../lib/dock.js" as D

// The Dock's settings (pins, magnification, auto-hide, icon size), kept in
// Preferences as the dock.* keys.
QtObject {
    id: root

    property var prefs: null

    readonly property var pins: root.prefs ? root.prefs.values["dock.pins"] : D.DEFAULT_PINS
    readonly property bool magnify: root.prefs ? root.prefs.values["dock.magnify"] : false
    readonly property bool autohide: root.prefs ? root.prefs.values["dock.autohide"] : false
    // The size slider previews while dragging (-1 = not dragging).
    property int _preview: -1
    readonly property int iconSize: root._preview >= 0 ? root._preview
        : root.prefs ? root.prefs.values["dock.iconSize"] : D.ICON_SIZE_DEFAULT

    function setPins(p) {
        root.prefs.set("dock.pins", p);
    }

    function setMagnify(b) {
        root.prefs.set("dock.magnify", b);
    }

    function setAutohide(b) {
        root.prefs.set("dock.autohide", b);
    }

    // `save: false` previews (a slider drag); the release saves.
    function setIconSize(v, save) {
        if (save === false) {
            root._preview = D.clampIconSize(v);
            return;
        }
        root._preview = -1;
        root.prefs.set("dock.iconSize", D.clampIconSize(v));
    }
}
