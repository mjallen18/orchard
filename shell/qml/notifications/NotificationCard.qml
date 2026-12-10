pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../controlcentre"
import "../lib/notifications.js" as N

// One notification as a glass card: icon, app, age, bold summary, body, thumbnail.
// Hover reveals the close button, action buttons and (when the app supports it)
// an inline reply field. Used for banners and for the Notification Centre.
GlassModule {
    id: root

    // Entry shape: {id, key, appName, appIcon, summary, body, image, urgency, time, live}
    property var entry: null
    // The Notifications service (activate/dismiss/invokeAction/sendReply/...).
    property var notifications: null
    // Longer body (Notification Centre) instead of the two-line banner body.
    property bool expanded: false
    // Stacked-banner count shown as "+N" beside the app name; 0 hides it.
    property int extraCount: 0
    readonly property bool hovered: hover.hovered
    readonly property bool replying: root.replyActive
    // The host surface should take (on) / give back (off) keyboard focus.
    signal replyFocusRequested(bool on)

    property bool replyActive: false
    // The x button, so a host overlay can hit-test its real geometry.
    readonly property Item closeButton: closeBtn
    readonly property var e: root.entry ? root.entry : ({})
    readonly property string replyHint: root.notifications && root.entry ? root.notifications.replyPlaceholder(root.e.id) : ""
    readonly property var actions: {
        if (!root.notifications || !root.entry)
            return [];
        return root.notifications.liveActions(root.e.id).filter(a => a.identifier !== "default");
    }
    readonly property bool showExtras: root.hovered || root.replyActive
    readonly property bool hasExtras: root.actions.length > 0 || root.replyHint !== ""

    function asSource(s) {
        var v = String(s || "");
        if (v === "")
            return "";
        if (v.indexOf("://") >= 0)
            return v;
        if (v.charAt(0) === "/")
            return "file://" + v;
        return Quickshell.iconPath(v, true);
    }

    // The app's own icon, as macOS shows it: its desktop entry's icon, else
    // the icon the notification names, else a generic one. (An unknown app
    // used to get the generic executable icon even when it named its own.)
    function iconSource() {
        var w = root.notifications ? root.notifications.windows : null;
        var en = w && root.e.key ? w.entry(root.e.key) : null;
        if (en && en.icon)
            return String(Quickshell.iconPath(en.icon, "application-x-executable"));
        var s = root.asSource(root.e.appIcon);
        return s !== "" ? s : Quickshell.iconPath("dialog-information");
    }

    // Re-assert field focus once the surface has taken exclusive keyboard focus.
    function focusReply() {
        if (root.replyActive)
            reply.forceActiveFocus();
    }

    function cancelReply() {
        if (!root.replyActive)
            return;
        root.replyActive = false;
        reply.text = "";
        root.replyFocusRequested(false);
    }

    onHoveredChanged: if (!root.hovered)
        root.cancelReply()

    radius: Tokens.notifRadius
    // The Control Centre's clear glass: macOS 27 banners match its modules.
    color: Tokens.notifFill
    implicitWidth: Tokens.notifWidth
    implicitHeight: Tokens.notifPadding * 2 + root.bodyHeight + (root.showExtras && root.hasExtras ? extras.implicitHeight + Tokens.notifGap : 0)

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        onClicked: if (root.notifications && root.entry)
            root.notifications.activate(root.e.id)
    }

    // macOS 27 banner layout: no app-name header; the icon is centred on
    // the text, and the time (or the close button, on hover) sits at the
    // end of the bold title line.
    readonly property real bodyHeight: Math.max(texts.implicitHeight, Tokens.notifIconSize)

    Image {
        id: icon
        x: Tokens.notifPadding
        y: Tokens.notifPadding + (root.bodyHeight - height) / 2
        width: Tokens.notifIconSize
        height: Tokens.notifIconSize
        source: root.iconSource()
        sourceSize: Qt.size(Tokens.notifIconSize * 2, Tokens.notifIconSize * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
    }

    Image {
        id: thumb
        // Hidden when it only repeats the app icon (notify-send -i sets both).
        visible: source.toString() !== "" && source.toString() !== icon.source.toString()
        x: root.width - Tokens.notifPadding - width
        y: Tokens.notifPadding + (root.bodyHeight - height) / 2
        width: Tokens.notifThumbSize
        height: Tokens.notifThumbSize
        source: root.asSource(root.e.image)
        sourceSize: Qt.size(Tokens.notifThumbSize * 2, Tokens.notifThumbSize * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    Column {
        id: texts
        x: Tokens.notifPadding * 2 + Tokens.notifIconSize
        y: Tokens.notifPadding
        width: root.width - x - Tokens.notifPadding - (thumb.visible ? Tokens.notifThumbSize + Tokens.notifGap : 0)
        spacing: 1

        Item {
            width: parent.width
            height: Math.max(titleText.implicitHeight, Tokens.notifCloseSize)

            Text {
                id: titleText
                anchors.left: parent.left
                anchors.right: meta.left
                anchors.rightMargin: Tokens.notifGap
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                // A notification with no summary falls back to its app's name.
                text: String(root.e.summary || root.e.appName || "")
                color: Tokens.textPrimary
                elide: Text.ElideRight
                maximumLineCount: 1
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.notifTitleFont
                font.weight: Font.Bold
            }

            Row {
                id: meta
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Tokens.notifGap / 2

                Text {
                    visible: root.extraCount > 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: "+" + root.extraCount
                    color: Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.notifMetaFont
                    font.weight: Font.DemiBold
                }

                Text {
                    visible: !root.hovered
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.entry ? N.relativeTime(root.e.time, clock.date.getTime()) : ""
                    color: Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.notifMetaFont
                }

                Rectangle {
                    id: closeBtn
                    visible: root.hovered
                    anchors.verticalCenter: parent.verticalCenter
                    width: Tokens.notifCloseSize
                    height: Tokens.notifCloseSize
                    radius: width / 2
                    color: Tokens.buttonFill
                    Text {
                        anchors.centerIn: parent
                        text: "\u00d7"
                        color: Tokens.textPrimary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.notifTitleFont
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: if (root.notifications && root.entry)
                            root.notifications.dismiss(root.e.id)
                    }
                }
            }
        }

        Text {
            width: parent.width
            visible: text !== ""
            textFormat: Text.StyledText
            text: N.sanitizeBody(String(root.e.body || ""))
            color: Tokens.textPrimary
            wrapMode: Text.Wrap
            elide: Text.ElideRight
            maximumLineCount: root.expanded ? Tokens.notifExpandedLines : 2
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.notifBodyFont
        }
    }

    Column {
        id: extras
        visible: root.showExtras && root.hasExtras
        x: texts.x
        y: Tokens.notifPadding + root.bodyHeight + Tokens.notifGap
        width: root.width - x - Tokens.notifPadding
        spacing: Tokens.notifGap

        Flow {
            width: parent.width
            spacing: Tokens.notifGap
            visible: root.actions.length > 0

            Repeater {
                model: root.actions

                delegate: Rectangle {
                    id: btn
                    required property var modelData
                    width: label.implicitWidth + Tokens.notifPadding * 2
                    height: Tokens.notifButtonHeight
                    radius: Tokens.buttonRadius
                    color: Tokens.buttonFill
                    Text {
                        id: label
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: btn.modelData.text
                        color: Tokens.textPrimary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.notifBodyFont
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.notifications.invokeAction(root.e.id, btn.modelData.identifier)
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: Tokens.notifButtonHeight
            visible: root.replyHint !== ""
            radius: Tokens.buttonRadius
            color: Tokens.buttonFill

            TextInput {
                id: reply
                anchors.fill: parent
                anchors.leftMargin: Tokens.notifGap
                anchors.rightMargin: Tokens.notifGap
                verticalAlignment: TextInput.AlignVCenter
                color: Tokens.textPrimary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.notifBodyFont
                clip: true

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (reply.text !== "")
                            root.notifications.sendReply(root.e.id, reply.text);
                        root.cancelReply();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        root.cancelReply();
                        event.accepted = true;
                    }
                }

                Text {
                    visible: reply.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: root.replyHint
                    color: Tokens.textSecondary
                    font: reply.font
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.replyActive
                onClicked: {
                    root.replyActive = true;
                    root.replyFocusRequested(true);
                    Qt.callLater(() => reply.forceActiveFocus());
                }
            }
        }
    }
}
