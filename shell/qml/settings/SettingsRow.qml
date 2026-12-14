import QtQuick
import ".."

// One row of a SettingsGroup: optional leading item, a title (and optional
// subtitle), and trailing items laid out right to left. Separator above every
// row but the first, inset to the text.
Item {
    id: root

    property string title: ""
    property string subtitle: ""
    // A locked setting (programs.orchard.lockedSettings): the row's controls
    // are disabled and say who decides.
    property bool locked: false
    property color subtitleColor: Tokens.textSecondary
    property bool first: false
    property bool hovered: hoverHandler.hovered
    property int leadingWidth: leadingBox.children.length > 0 ? Tokens.setRowTile + 10 : 0
    default property alias trailing: trailingRow.data
    property alias leading: leadingBox.data
    signal clicked

    enabled: !root.locked

    width: parent ? parent.width : 0
    height: Tokens.setRowHeight

    Rectangle {
        visible: !root.first
        x: Tokens.setRowPadX + root.leadingWidth
        width: parent.width - x
        height: 1
        color: Tokens.setSeparator
    }

    // HoverHandler, not a hovering MouseArea: it stays hovered while the
    // pointer is over the row's own buttons.
    HoverHandler {
        id: hoverHandler
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        onClicked: root.clicked()
    }

    Item {
        id: leadingBox
        x: Tokens.setRowPadX
        width: Tokens.setRowTile
        height: Tokens.setRowTile
        anchors.verticalCenter: parent.verticalCenter
    }

    Column {
        x: Tokens.setRowPadX + root.leadingWidth
        width: trailingRow.x - x - 8
        anchors.verticalCenter: parent.verticalCenter

        Text {
            width: parent.width
            text: root.title
            elide: Text.ElideRight
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setFontSize
        }
        Text {
            visible: text !== ""
            width: parent.width
            text: root.locked ? "Set by your administrator" : root.subtitle
            elide: Text.ElideRight
            color: root.subtitleColor
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setCaptionSize
        }
    }

    Row {
        id: trailingRow
        anchors.right: parent.right
        anchors.rightMargin: Tokens.setRowPadX
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        layoutDirection: Qt.LeftToRight
    }
}
