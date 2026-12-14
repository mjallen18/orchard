pragma ComponentBehavior: Bound
import QtQuick
import ".."

// A macOS pop-up button ("Configure IPv4: Using DHCP ⌃⌄"): shows the chosen
// item and opens a list of the others over the window. `model` is
// [{value, label}]; choosing emits picked(value), the owner sets `value`.
Rectangle {
    id: root

    property var model: []
    property string value: ""
    property bool open: false
    signal picked(string value)

    readonly property string shownLabel: {
        for (var i = 0; i < root.model.length; i++)
            if (root.model[i].value === root.value)
                return root.model[i].label;
        return root.value;
    }

    implicitWidth: Math.max(label.implicitWidth + 40, 120)
    implicitHeight: Tokens.setButtonHeight
    width: implicitWidth
    height: implicitHeight
    radius: 6
    color: Tokens.setButtonFill
    opacity: root.enabled ? 1 : 0.4

    onEnabledChanged: if (!enabled) root.open = false

    Text {
        id: label
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        text: root.shownLabel
        color: Tokens.textPrimary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }

    // The accent square with up/down chevrons.
    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 3
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        radius: 4
        color: Tokens.accent
        Canvas {
            anchors.fill: parent
            onPaint: {
                var c = getContext("2d");
                c.reset();
                c.strokeStyle = "white";
                c.lineWidth = 1.5;
                c.lineCap = "round";
                c.lineJoin = "round";
                c.beginPath();
                c.moveTo(5, 6.5);
                c.lineTo(8, 3.5);
                c.lineTo(11, 6.5);
                c.moveTo(5, 9.5);
                c.lineTo(8, 12.5);
                c.lineTo(11, 9.5);
                c.stroke();
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (!root.open) {
                const win = root.Window.contentItem;
                const p = root.mapToItem(win, 0, root.height + 4);
                menu.x = Math.max(4, Math.min(p.x, win.width - menu.width - 4));
                menu.y = Math.max(4, Math.min(p.y, win.height - menu.height - 4));
                // Scrolled to the chosen item.
                var i = root.model.findIndex(m => m.value === root.value);
                scroll.contentY = Math.max(0, Math.min(i * 24 - scroll.height / 2 + 12,
                                                       scroll.contentHeight - scroll.height));
            }
            root.open = !root.open;
        }
    }

    // Outside the button, over the whole window: a click elsewhere closes.
    MouseArea {
        parent: root.Window.contentItem
        visible: root.open
        anchors.fill: parent
        z: 999
        onClicked: root.open = false
    }

    Rectangle {
        id: menu
        parent: root.Window.contentItem
        visible: root.open
        z: 1000
        // Measured apart from the rows, which take the menu's width.
        width: Math.max(root.width, measure.implicitWidth + 34 + 10)
        // A long list (fonts) scrolls inside the window's height.
        height: Math.min(items.implicitHeight + 10, parent ? parent.height - 8 : items.implicitHeight + 10)
        radius: 8
        color: Tokens.setPopUpFill
        border.width: 1
        border.color: Tokens.setSeparator

        Column {
            id: measure
            visible: false
            Repeater {
                model: root.model
                delegate: Text {
                    required property var modelData
                    text: modelData.label
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.setFontSize
                }
            }
        }

        Flickable {
            id: scroll
            x: 5
            y: 5
            width: parent.width - 10
            height: parent.height - 10
            contentHeight: items.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Column {
                id: items
                width: scroll.width
                Repeater {
                    model: root.model
                    delegate: Rectangle {
                        id: item
                        required property var modelData
                        width: items.width
                        height: 24
                        radius: 5
                        color: itemArea.containsMouse ? Tokens.accent : "transparent"
                        Text {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            visible: item.modelData.value === root.value
                            text: "✓"
                            color: itemArea.containsMouse ? Tokens.textOnAccent : Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.setCaptionSize
                        }
                        Text {
                            id: itemText
                            x: 24
                            anchors.verticalCenter: parent.verticalCenter
                            text: item.modelData.label
                            color: itemArea.containsMouse ? Tokens.textOnAccent : Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.setFontSize
                        }
                        MouseArea {
                            id: itemArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                root.open = false;
                                root.picked(item.modelData.value);
                            }
                        }
                    }
                }
            }
        }
    }
}
