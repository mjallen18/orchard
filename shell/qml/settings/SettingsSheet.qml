import QtQuick
import ".."

// A sheet over the window's content (Details, Other…, confirmations): dims
// the window and swallows clicks outside the card. Content goes in the card's
// column; Escape closes.
Item {
    id: root

    property bool open: false
    property string title: ""
    // Wider for sheets with their own sidebar (Network > Details).
    property int cardWidth: Tokens.setSheetWidth
    default property alias content: column.data
    signal dismissed

    anchors.fill: parent
    visible: root.open
    z: 100

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.35)
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {}
    }

    Rectangle {
        id: card
        width: root.cardWidth
        // A tall sheet scrolls inside the window.
        height: Math.min(column.implicitHeight + Tokens.setPadding * 2, root.height - 32)
        anchors.centerIn: parent
        radius: Tokens.sheetRadius
        color: Tokens.setSheetFill
        border.width: 1
        border.color: Tokens.setSeparator

        FocusScope {
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.dismissed()

            Flickable {
                id: scroll
                x: Tokens.setPadding
                y: Tokens.setPadding
                width: parent.width - Tokens.setPadding * 2
                height: parent.height - Tokens.setPadding * 2
                contentHeight: column.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

            Column {
                id: column
                width: scroll.width
                spacing: 14

                Text {
                    visible: root.title !== ""
                    width: parent.width
                    text: root.title
                    wrapMode: Text.Wrap
                    color: Tokens.textPrimary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.setFontSize
                    font.weight: Font.Bold
                }
            }
            }
        }
    }
}
