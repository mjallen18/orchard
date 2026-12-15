pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../controlcentre"
import "../lib/notifications.js" as N

// Notification Centre: a full-screen transparent layer on the focused monitor
// (the empty area catches the click that closes it) holding one glass panel
// that slides in from the right edge, below the bar. Entries are grouped per
// app, newest first.
PanelWindow {
    id: root

    // The Notifications service.
    property var notifications: null
    // services/Preferences.qml: the calendar's first day of the week.
    property var prefs: null
    property bool open: false

    // What is rendered. While the pointer is inside the panel this is a frozen
    // copy of the history so cards never move under the cursor.
    property var shown: []
    // gkey -> true for expanded groups.
    property var expandedMap: ({})

    readonly property var groupList: N.groups(root.shown)
    readonly property real innerWidth: Tokens.ncWidth - Tokens.ncPadding * 2

    function toggle() {
        if (root.open) {
            root.open = false;
            return;
        }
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
        root.refresh();
        root.open = true;
    }

    function refresh() {
        root.shown = root.notifications ? root.notifications.history : [];
        // Forget expansion state of groups that no longer exist.
        var live = {};
        N.groups(root.shown).forEach(g => {
            live[g.gkey] = true;
        });
        var m = {};
        var changed = false;
        Object.keys(root.expandedMap).forEach(k => {
            if (live[k])
                m[k] = true;
            else
                changed = true;
        });
        if (changed)
            root.expandedMap = m;
    }

    function toggleGroup(gkey) {
        var m = Object.assign({}, root.expandedMap);
        if (m[gkey])
            delete m[gkey];
        else
            m[gkey] = true;
        root.expandedMap = m;
    }

    onOpenChanged: {
        if (root.notifications) {
            root.notifications.centreOpen = root.open;
            if (root.open)
                root.notifications.banners.slice().forEach(b => root.notifications.hideBanner(b.id));
        }
        if (root.open)
            Qt.callLater(() => keys.forceActiveFocus());
        else
            root.expandedMap = ({});
    }

    Connections {
        target: root.notifications
        function onHistoryChanged() {
            // Changes made elsewhere wait while the pointer is in the panel.
            if (!hover.hovered)
                root.refresh();
        }
    }

    // The cards talk to the service through this wrapper so the user's own
    // dismiss/clear/activate refreshes the frozen snapshot at once. The
    // service tolerates ids that are already gone.
    QtObject {
        id: proxy
        readonly property var windows: root.notifications ? root.notifications.windows : null
        // The centre holds exclusive keyboard focus, which stops the compositor
        // focusing the app: close first, act after the handoff gap.
        property var pendingCall: null
        function deferred(fn) {
            root.open = false;
            proxy.pendingCall = fn;
            handoff.restart();
        }
        function activate(id) {
            proxy.deferred(() => root.notifications.activate(id));
        }
        // Dismiss/clear only drop the entries from the snapshot, so nothing
        // else shifts under a hovering pointer.
        function dismiss(id) {
            root.notifications.dismiss(id);
            root.shown = N.removeId(root.shown, id);
        }
        function invokeAction(id, identifier) {
            proxy.deferred(() => root.notifications.invokeAction(id, identifier));
        }
        function sendReply(id, text) {
            root.notifications.sendReply(id, text);
            root.refresh();
        }
        function clearGroup(gkey) {
            root.notifications.clearGroup(gkey);
            var m = Object.assign({}, root.expandedMap);
            delete m[gkey];
            root.expandedMap = m;
            root.shown = N.removeGroup(root.shown, gkey);
        }
        function clearAll() {
            root.notifications.clearAll();
            root.refresh();
        }
        function liveActions(id) {
            return root.notifications ? root.notifications.liveActions(id) : [];
        }
        function replyPlaceholder(id) {
            return root.notifications ? root.notifications.replyPlaceholder(id) : "";
        }
    }

    Timer {
        id: handoff
        interval: Tokens.ncHandoffMs
        onTriggered: {
            var fn = proxy.pendingCall;
            proxy.pendingCall = null;
            if (fn)
                fn();
            root.refresh();
        }
    }

    // Stay mapped while the slide-out runs.
    visible: root.open || panel.x < root.width
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-notifcentre"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // Leave the bar uncovered so its clock still toggles the panel.
    // qmllint disable missing-property
    margins {
        top: Tokens.barHeight
    }
    // qmllint enable missing-property

    // Click outside the panel closes.
    MouseArea {
        anchors.fill: parent
        onClicked: root.open = false
    }

    // macOS 27 has no sheet behind Notification Center: each card is its own
    // glass over the wallpaper. This column only positions and slides them.
    Item {
        id: panel
        y: Tokens.notifTopGap
        width: Tokens.ncWidth
        height: root.height - Tokens.notifTopGap * 2
        x: root.open ? root.width - width - Tokens.notifRightMargin : root.width

        Behavior on x {
            NumberAnimation {
                duration: Tokens.notifSlideMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }

        HoverHandler {
            id: hover
            onHoveredChanged: if (!hover.hovered)
                root.refresh()
        }

        // Swallow clicks on the cards' column so they do not reach the closing
        // area behind; the empty space below the last card closes, as on macOS.
        MouseArea {
            width: parent.width
            height: Math.min(parent.height, header.height + Tokens.ncGroupGap + list.implicitHeight)
        }

        FocusScope {
            id: keys
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.open = false

            Item {
                id: header
                x: Tokens.ncPadding
                y: Tokens.ncPadding
                width: root.innerWidth
                height: Tokens.notifButtonHeight

                Rectangle {
                    visible: root.groupList.length > 0
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: clearAllLabel.implicitWidth + Tokens.notifPadding * 2
                    height: Tokens.notifButtonHeight
                    radius: height / 2
                    // On the wallpaper: the cards' glass in light mode.
                    color: Tokens.dark ? Tokens.buttonFill : Tokens.ccCardFill
                    Text {
                        id: clearAllLabel
                        anchors.centerIn: parent
                        text: "Clear All"
                        color: Tokens.textPrimary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.notifBodyFont
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: proxy.clearAll()
                    }
                }
            }

            Flickable {
                x: Tokens.ncPadding
                y: header.y + header.height + Tokens.ncGroupGap
                width: root.innerWidth
                height: parent.height - y - Tokens.ncPadding
                contentWidth: width
                contentHeight: list.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: list
                    width: parent.width
                    spacing: Tokens.ncGroupGap

                    CalendarWidget {
                        width: list.width
                        prefs: root.prefs
                    }

                    Text {
                        visible: root.groupList.length === 0
                        width: list.width
                        horizontalAlignment: Text.AlignHCenter
                        text: "No Notifications"
                        color: Tokens.textSecondary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.ncHeaderFont
                        font.weight: Font.DemiBold
                    }

                    Repeater {
                        model: root.groupList

                        delegate: NotificationGroup {
                            required property var modelData
                            width: list.width
                            group: modelData
                            notifications: proxy
                            expanded: root.expandedMap[modelData.gkey] === true
                            onToggleRequested: root.toggleGroup(modelData.gkey)
                        }
                    }
                }
            }
        }
    }
}
