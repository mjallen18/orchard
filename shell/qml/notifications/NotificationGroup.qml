pragma ComponentBehavior: Bound
import QtQuick
import ".."
import "../controlcentre"

// One app's notifications in the Notification Centre. Collapsed: the newest
// card with up to notifStackLayers cards peeking out behind it (a plain card
// for a single entry). Expanded: a header (app name, "Clear", "Show Less")
// above every entry.
Column {
    id: root

    // {gkey, appName, key, items} from lib/notifications.js groups().
    property var group: null
    // The Notifications service, or the Centre's wrapper around it.
    property var notifications: null
    property bool expanded: false

    signal toggleRequested

    readonly property var items: root.group ? root.group.items : []
    readonly property bool stacked: root.items.length > 1
    readonly property int layers: root.stacked ? Math.min(root.items.length - 1, Tokens.notifStackLayers) : 0

    spacing: Tokens.notifGap

    // ---- collapsed ----
    Item {
        id: collapsed
        visible: !root.expanded || !root.stacked
        width: root.width
        height: visible ? front.height + root.layers * Tokens.notifStackPeek : 0

        // The cards behind show only where they peek out below the front
        // card: the glass is translucent, so unclipped they showed through it.
        Item {
            // Starts 2 px up, under the front card's bottom rim, so no seam shows.
            y: front.height - 2
            width: collapsed.width
            height: Tokens.notifStackPeek * root.layers + 2
            clip: true
            z: -1

            Repeater {
                model: root.expanded ? 0 : root.layers

                delegate: GlassModule {
                    id: behind
                    required property int index
                    readonly property int depth: behind.index + 1
                    x: Tokens.notifStackInset * behind.depth
                    y: Tokens.notifStackPeek * behind.depth + 2 - front.height
                    width: collapsed.width - Tokens.notifStackInset * behind.depth * 2
                    height: front.height
                    z: -behind.depth
                    radius: Tokens.notifRadius
                    color: Tokens.notifFill
                }
            }
        }

        NotificationCard {
            id: front
            width: root.width
            entry: root.items.length > 0 ? root.items[0] : null
            notifications: root.notifications
            expanded: true
            extraCount: root.stacked ? root.items.length - 1 : 0
        }

        // A stack opens on click; the close corner clears the whole stack.
        // The card underneath keeps handling clicks for a single entry.
        MouseArea {
            id: stackArea
            anchors.fill: parent
            enabled: root.stacked && !root.expanded
            onClicked: mouse => {
                // The card's close (x) button; on a stack it clears the whole stack (macOS).
                var p = front.closeButton.mapToItem(stackArea, 0, 0);
                var onClose = mouse.x >= p.x && mouse.x <= p.x + front.closeButton.width && mouse.y >= p.y && mouse.y <= p.y + front.closeButton.height;
                if (onClose && front.hovered) {
                    if (root.notifications && root.group)
                        root.notifications.clearGroup(root.group.gkey);
                } else
                    root.toggleRequested();
            }
        }
    }

    // ---- expanded ----
    Item {
        visible: root.expanded && root.stacked
        width: root.width
        height: visible ? headerRow.implicitHeight : 0

        Text {
            anchors.left: parent.left
            anchors.leftMargin: Tokens.notifGap
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.group ? String(root.group.appName) : ""
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.ncHeaderFont
            font.weight: Font.Bold
        }

        Row {
            id: headerRow
            anchors.right: parent.right
            anchors.rightMargin: Tokens.notifGap
            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.notifGap

            Repeater {
                model: ["Show Less", "Clear"]

                delegate: Rectangle {
                    id: pill
                    required property string modelData
                    width: label.implicitWidth + Tokens.notifPadding * 2
                    height: Tokens.notifButtonHeight
                    radius: height / 2
                    color: Tokens.buttonFill
                    Text {
                        id: label
                        anchors.centerIn: parent
                        text: pill.modelData
                        color: Tokens.textPrimary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.notifBodyFont
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (pill.modelData === "Clear") {
                                if (root.notifications && root.group)
                                    root.notifications.clearGroup(root.group.gkey);
                            } else
                                root.toggleRequested();
                        }
                    }
                }
            }
        }
    }

    Repeater {
        model: root.expanded && root.stacked ? root.items : []

        delegate: NotificationCard {
            required property var modelData
            width: root.width
            entry: modelData
            notifications: root.notifications
            expanded: true
        }
    }
}
