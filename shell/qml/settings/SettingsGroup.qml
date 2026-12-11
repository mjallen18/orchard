import QtQuick
import ".."

// A rounded group of rows (macOS grouped form). Children are stacked; rows
// draw their own separators, so the first child should set `first: true`.
Rectangle {
    id: root

    property string title: ""
    default property alias rows: column.data

    width: parent ? parent.width : 0
    height: header.height + body.height
    color: "transparent"

    Item {
        id: header
        visible: root.title !== ""
        width: parent.width
        height: visible ? headerText.implicitHeight + Tokens.setSectionTitleGap : 0

        Text {
            id: headerText
            x: 4
            text: root.title
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setFontSize
            font.weight: Font.DemiBold
        }
    }

    Rectangle {
        id: body
        y: header.height
        width: parent.width
        height: column.implicitHeight
        radius: Tokens.setGroupRadius
        color: Tokens.setGroupFill
        clip: true

        Column {
            id: column
            width: parent.width
        }
    }
}
