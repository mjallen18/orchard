pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../settings"

// One Spotlight result: icon, label and detail on a rounded pill that turns
// accent blue while selected. `item` is a lib/spotlight.js result item.
Item {
    id: root

    property var item: null
    property bool selected: false
    // The Top Hit row is taller and uses the large icon.
    property bool topHit: false

    signal hovered
    signal activated

    readonly property int iconSize: root.topHit ? Tokens.spotlightTopHitIconSize : Tokens.spotlightIconSize
    readonly property string kind: root.item ? root.item.kind : ""
    readonly property url iconSource: {
        if (root.kind === "app")
            return root.item.icon;
        if (root.kind === "file")
            return Quickshell.iconPath("text-x-generic");
        if (root.kind === "clip" || root.kind === "clipoff")
            return Quickshell.iconPath("edit-paste", "text-x-generic");
        if (root.kind === "maths")
            return Quickshell.iconPath("accessories-calculator", "text-x-generic");
        return Quickshell.iconPath("internet-web-browser", "text-html");
    }

    width: parent ? parent.width : 0
    height: root.topHit ? Tokens.spotlightTopHitRowHeight : Tokens.spotlightRowHeight

    Rectangle {
        anchors.fill: parent
        radius: Tokens.spotlightRowRadius
        color: root.selected ? Tokens.spotlightSelectionColor : "transparent"
    }

    Item {
        id: icon
        x: Tokens.spotlightRowPadding
        anchors.verticalCenter: parent.verticalCenter
        width: root.iconSize
        height: root.iconSize

        Image {
            anchors.fill: parent
            visible: root.kind !== "pane"
            sourceSize.width: root.iconSize
            sourceSize.height: root.iconSize
            source: root.kind !== "pane" ? root.iconSource : ""
            asynchronous: true
        }
        // A Settings pane shows its sidebar tile.
        SettingsTile {
            visible: root.kind === "pane"
            anchors.centerIn: parent
            size: Math.round(root.iconSize * 0.84)
            glyph: root.kind === "pane" ? root.item.glyph : ""
            tint: root.kind === "pane" ? root.item.tint : "transparent"
        }
    }

    Column {
        anchors.left: icon.right
        anchors.leftMargin: Tokens.spotlightRowPadding
        anchors.right: parent.right
        anchors.rightMargin: Tokens.spotlightRowPadding
        anchors.verticalCenter: parent.verticalCenter

        Text {
            width: parent.width
            text: root.item ? root.item.label : ""
            elide: Text.ElideRight
            color: root.selected ? Tokens.spotlightSelectedText : Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.spotlightLabelFont
        }
        Text {
            width: parent.width
            visible: (root.topHit || root.kind === "file" || root.kind === "clip" || root.kind === "clipoff") && text !== ""
            text: root.item ? root.item.detail : ""
            elide: Text.ElideMiddle
            color: root.selected ? Tokens.spotlightSelectedText : Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.spotlightDetailFont
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        // Only real pointer travel selects: a list re-layout under a still
        // pointer re-delivers hover without moving it.
        property real lastX: -1
        property real lastY: -1
        onPositionChanged: mouse => {
            if (mouse.x === lastX && mouse.y === lastY)
                return;
            lastX = mouse.x;
            lastY = mouse.y;
            root.hovered();
        }
        onClicked: root.activated()
    }
}
