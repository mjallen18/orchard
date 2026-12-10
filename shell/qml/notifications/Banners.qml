pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../controlcentre"
import "../lib/notifications.js" as N

// Notification banners: a top-right overlay layer holding up to notifMaxBanners
// stacks (one per app, newest on top). Only the cards take pointer input and
// the surface takes no keyboard focus unless a reply field asks for it.
PanelWindow {
    id: root

    // The Notifications service.
    property var notifications: null

    // Stack key whose reply field holds keyboard focus ("" = none).
    property string replyKey: ""
    // skey -> stack, for the stacks currently wanted.
    property var stackMap: ({})
    // skey -> slider item of each non-leaving row; the input mask follows these.
    property var maskMap: ({})
    property var maskItems: []

    function setMask(skey, item) {
        var m = Object.assign({}, root.maskMap);
        if (item)
            m[skey] = item;
        else
            delete m[skey];
        root.maskMap = m;
        root.maskItems = Object.keys(m).map(k => m[k]);
    }

    function clearReply(skey) {
        if (root.replyKey === skey)
            root.replyKey = "";
    }

    readonly property var stacks: root.notifications ? N.bannerStacks(root.notifications.banners, Tokens.notifMaxBanners) : []

    function pickScreen() {
        var name = "";
        // qmllint disable missing-property
        if (Hyprland.focusedMonitor)
            name = Hyprland.focusedMonitor.name;
        // qmllint enable missing-property
        var screens = Quickshell.screens;
        var pick = screens.length > 0 ? screens[0] : null;
        for (var i = 0; i < screens.length; i++) {
            if (screens[i].name === name) {
                pick = screens[i];
                break;
            }
        }
        if (pick)
            root.screen = pick;
    }

    function indexOfKey(skey) {
        for (var i = 0; i < rows.count; i++)
            if (rows.get(i).skey === skey)
                return i;
        return -1;
    }

    function removeKey(skey) {
        var i = root.indexOfKey(skey);
        if (i >= 0)
            rows.remove(i);
    }

    // Reconcile the row model with the stacks. Rows for vanished stacks stay
    // (flagged leaving by their delegate) until their slide-out finishes.
    function sync() {
        var map = {};
        for (var i = 0; i < root.stacks.length; i++)
            map[root.stacks[i].skey] = root.stacks[i];
        if (rows.count === 0 && root.stacks.length > 0)
            root.pickScreen();
        root.stackMap = map;
        for (var j = 0; j < root.stacks.length; j++) {
            var k = root.stacks[j].skey;
            var at = root.indexOfKey(k);
            if (at < 0)
                rows.insert(j, {
                    skey: k
                });
            else if (at !== j)
                rows.move(at, j, 1);
        }
    }

    onStacksChanged: root.sync()

    visible: rows.count > 0 && !(root.notifications && (root.notifications.centreOpen || root.notifications.controlCentreOpen))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Tokens.notifWidth + Tokens.notifRightMargin
    implicitHeight: Math.max(1, column.height)
    WlrLayershell.namespace: "orchard-banners"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.replyKey !== "" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        right: true
    }
    margins {
        top: Tokens.barHeight + Tokens.notifTopGap
    }

    Connections {
        target: root.notifications
        function onCentreOpenChanged() {
            if (root.notifications.centreOpen)
                root.replyKey = "";
        }
        function onControlCentreOpenChanged() {
            if (root.notifications.controlCentreOpen)
                root.replyKey = "";
        }
    }

    // Only the live cards catch the pointer; leaving rows drop out at once.
    mask: Region {
        regions: maskRegions.instances
    }

    Variants {
        id: maskRegions
        model: root.maskItems

        Region {
            required property var modelData
            item: modelData
        }
    }

    ListModel {
        id: rows
    }

    Column {
        id: column
        width: Tokens.notifWidth
        spacing: Tokens.notifGap

        Repeater {
            model: rows

            delegate: Item {
                id: d
                required property string skey

                readonly property var stack: root.stackMap[d.skey]
                property var lastStack: d.stack
                readonly property bool leaving: !(d.skey in root.stackMap)
                readonly property bool hovered: stackHover.hovered
                readonly property int layers: d.lastStack ? Math.min(d.lastStack.count - 1, Tokens.notifStackLayers) : 0
                property bool shown: false
                property string armedKey: ""

                function rearm() {
                    timer.stop();
                    if (d.leaving || d.hovered || root.replyKey === d.skey || !d.lastStack)
                        return;
                    var ms = root.notifications.bannerTimeout(d.lastStack.top.id);
                    if (ms > 0) {
                        timer.interval = ms;
                        timer.start();
                    }
                }

                onStackChanged: {
                    if (!d.stack)
                        return;
                    d.lastStack = d.stack;
                    var key = d.stack.top.id + ":" + d.stack.top.serial;
                    if (key !== d.armedKey) {
                        d.armedKey = key;
                        d.rearm();
                    }
                }
                onHoveredChanged: d.rearm()
                onLeavingChanged: {
                    if (d.leaving) {
                        root.clearReply(d.skey);
                        card.cancelReply();
                        root.setMask(d.skey, null);
                        removeTimer.restart();
                    } else {
                        root.setMask(d.skey, slider);
                        removeTimer.stop();
                    }
                    d.rearm();
                }
                Component.onDestruction: {
                    root.clearReply(d.skey);
                    root.setMask(d.skey, null);
                }
                Component.onCompleted: {
                    if (d.stack) {
                        d.armedKey = d.stack.top.id + ":" + d.stack.top.serial;
                        d.rearm();
                    }
                    if (!d.leaving)
                        root.setMask(d.skey, slider);
                    Qt.callLater(() => d.shown = true);
                }

                Connections {
                    target: root
                    function onReplyKeyChanged() {
                        d.rearm();
                        if (root.replyKey === d.skey)
                            Qt.callLater(card.focusReply);
                    }
                }

                width: Tokens.notifWidth
                height: card.height + d.layers * Tokens.notifStackPeek

                Timer {
                    id: timer
                    onTriggered: {
                        if (!d.lastStack || !root.notifications)
                            return;
                        var ids = N.stackIds(root.notifications.banners, d.lastStack.gkey, Number(d.skey.slice(d.skey.lastIndexOf("#") + 1)));
                        // Sticky (critical) banners outlive this timer; they
                        // become the stack's top and stay.
                        for (var i = 0; i < ids.length; i++)
                            if (root.notifications.bannerTimeout(ids[i]) > 0)
                                root.notifications.hideBanner(ids[i]);
                    }
                }

                Timer {
                    id: removeTimer
                    interval: Tokens.notifSlideMs
                    onTriggered: root.removeKey(d.skey)
                }

                Item {
                    id: slider
                    width: parent.width
                    height: parent.height
                    x: d.shown && !d.leaving ? 0 : Tokens.notifWidth + Tokens.notifRightMargin

                    Behavior on x {
                        NumberAnimation {
                            duration: Tokens.notifSlideMs
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.easing.concat([1, 1])
                        }
                    }

                    HoverHandler {
                        id: stackHover
                    }

                    // Cards peeking out below the top one.
                    Repeater {
                        model: d.layers

                        delegate: GlassModule {
                            id: behind
                            required property int index
                            readonly property int depth: behind.index + 1
                            x: Tokens.notifStackInset * behind.depth
                            y: Tokens.notifStackPeek * behind.depth
                            width: parent.width - Tokens.notifStackInset * behind.depth * 2
                            height: card.height
                            z: -behind.depth
                            radius: Tokens.notifRadius
                            color: Tokens.menuTint
                        }
                    }

                    NotificationCard {
                        id: card
                        width: Tokens.notifWidth
                        entry: d.lastStack ? d.lastStack.top : null
                        notifications: root.notifications
                        extraCount: d.lastStack ? d.lastStack.count - 1 : 0
                        onReplyFocusRequested: on => {
                            if (on)
                                root.replyKey = d.skey;
                            else
                                root.clearReply(d.skey);
                        }
                    }
                }
            }
        }
    }
}
