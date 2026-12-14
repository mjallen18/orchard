import QtQuick
import "../bar"
import ".."

// One clickable row of a Control Centre list. With an icon it gets the macOS
// circle: accent with a white glyph when `checked` (connected), grey otherwise.
Item {
    id: root

    property string text: ""
    property string subtitle: ""
    property string iconName: ""
    property string trailingIcon: ""
    property bool checked: false
    // A connection is in progress: the circle pulses and clicks are ignored.
    property bool busy: false
    // The subtitle reports a failure.
    property bool failed: false
    signal clicked

    width: parent ? parent.width : 0
    height: Tokens.ccRowHeight + 4

    Rectangle {
        anchors.fill: parent
        radius: Tokens.menuItemRadius
        color: mouse.containsMouse ? Tokens.subtleFill : "transparent"
    }

    Rectangle {
        id: circle
        visible: root.iconName !== ""
        x: Tokens.menuItemPaddingX - 4
        anchors.verticalCenter: parent.verticalCenter
        width: 26
        height: 26
        radius: 13
        color: root.checked ? Tokens.accent : Tokens.ccIconOffFill

        SequentialAnimation on opacity {
            running: root.busy
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { to: 0.4; duration: 600; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
        }

        Glyph {
            anchors.centerIn: parent
            implicitSize: 14
            name: root.iconName
            color: root.checked ? "white" : Tokens.textPrimary
        }
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter
        x: circle.visible ? circle.x + circle.width + 10 : Tokens.menuItemPaddingX
        width: parent.width - x - Tokens.menuItemPaddingX - (trailing.visible ? Tokens.iconSize + 6 : 0)

        Text {
            width: parent.width
            text: root.text
            elide: Text.ElideRight
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.panelFontSize
        }
        Text {
            width: parent.width
            visible: root.subtitle !== ""
            text: root.subtitle
            elide: Text.ElideRight
            color: root.failed ? Tokens.errorColor : Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.panelFontSize - 2
        }
    }

    Glyph {
        id: trailing
        visible: root.trailingIcon !== ""
        anchors.right: parent.right
        anchors.rightMargin: Tokens.menuItemPaddingX
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: 12
        name: root.trailingIcon
        color: Tokens.textSecondary
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: if (!root.busy) root.clicked()
    }
}
