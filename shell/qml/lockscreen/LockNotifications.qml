pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../controlcentre"
import "../lib/lock.js" as L
import "../lib/notifications.js" as N

// Notifications received since the lock started, one glass bar per app with
// only its name, icon and a count. Never summary or body text, and rows do
// nothing when tapped. Both files are best effort: missing or corrupt means
// an empty list, and nothing here can delay unlocking.
Column {
    id: root

    property double lockStart: 0
    property var groups: []
    property var history: []
    property bool focusOn: false

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/orchard"

    function recompute() {
        root.groups = L.lockGroups(root.history, root.lockStart, root.focusOn);
    }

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

    spacing: Tokens.lockStackGap

    onLockStartChanged: recompute()

    FileView {
        id: historyFile
        path: root.dir + "/notifications.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root.history = N.parseHistory(text(), Date.now());
            root.recompute();
        }
    }

    FileView {
        id: focusFile
        path: root.dir + "/focus.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root.focusOn = N.parseFocus(text());
            root.recompute();
        }
    }

    Repeater {
        model: root.groups
        delegate: GlassModule {
            id: row
            required property var modelData
            width: Tokens.lockRowWidth
            height: Tokens.lockRowHeight
            radius: Tokens.lockRowRadius

            Image {
                id: icon
                anchors.left: parent.left
                anchors.leftMargin: Tokens.lockRowPadding
                anchors.verticalCenter: parent.verticalCenter
                width: Tokens.lockRowIconSize
                height: width
                sourceSize.width: width
                sourceSize.height: height
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                // An unresolvable icon falls back to the generic one, and a
                // failed load is hidden rather than drawn as Qt's checkerboard.
                property bool fallback: false
                visible: status === Image.Ready
                source: {
                    var s = icon.fallback ? "" : root.asSource(row.modelData.appIcon);
                    return s !== "" ? s : Quickshell.iconPath("dialog-information");
                }
                onStatusChanged: if (status === Image.Error)
                    icon.fallback = true
            }

            Text {
                anchors.left: icon.right
                anchors.leftMargin: Tokens.lockRowPadding
                anchors.right: countText.left
                anchors.rightMargin: Tokens.lockRowPadding
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: row.modelData.appName
                elide: Text.ElideRight
                color: Tokens.textPrimary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.panelFontSize
                font.weight: Font.DemiBold
            }

            Text {
                id: countText
                anchors.right: parent.right
                anchors.rightMargin: Tokens.lockRowPadding
                anchors.verticalCenter: parent.verticalCenter
                text: L.countLabel(row.modelData.count)
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.ccTileSubtitleSize
            }
        }
    }
}
