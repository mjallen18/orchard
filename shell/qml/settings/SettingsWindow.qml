pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../lib/settings.js" as St

// System Settings: an ordinary app window (Hyprland sees class org.quickshell,
// title "System Settings"), with macOS 27's floating sidebar and the Wi-Fi
// and Bluetooth panes. The window draws its own traffic lights and drags by
// its empty top area.
FloatingWindow {
    id: root

    property string pane: "wifi"

    function show(name) {
        root.pane = St.pane(name);
        if (root.visible) {
            // Already open: bring it forward.
            Quickshell.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({ window = "title:^System Settings$" }))']);
        }
        root.visible = true;
    }

    title: "System Settings"
    visible: false
    color: Tokens.setWindowFill
    implicitWidth: Tokens.setWidth
    implicitHeight: Tokens.setHeight
    minimumSize: Qt.size(Tokens.setWidth, 420)
    maximumSize: Qt.size(Tokens.setWidth, 2000)

    readonly property var items: [
        { id: "wifi", label: "Wi-Fi", glyph: "wifi-3" },
        { id: "bluetooth", label: "Bluetooth", glyph: "bluetooth-on" }
    ]

    component Traffic: Rectangle {
        id: light
        property color tint: "#ff5f57"
        property bool live: true
        signal clicked
        width: Tokens.setTrafficSize
        height: Tokens.setTrafficSize
        radius: width / 2
        color: light.live ? light.tint : Qt.rgba(1, 1, 1, 0.18)
        border.width: 0.5
        border.color: Qt.rgba(0, 0, 0, 0.25)
        MouseArea {
            anchors.fill: parent
            enabled: light.live
            onClicked: light.clicked()
        }
    }

    Item {
        id: content
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.visible = false

        // Drag the window by any empty part of the top strip.
        MouseArea {
            width: parent.width
            height: Tokens.setToolbarHeight
            onPressed: root.startSystemMove()
        }

        // Sidebar.
        Rectangle {
            id: sidebar
            x: Tokens.setSidebarInset
            y: Tokens.setSidebarInset
            width: Tokens.setSidebarWidth
            height: parent.height - Tokens.setSidebarInset * 2
            radius: Tokens.setSidebarRadius
            color: Tokens.setSidebarFill
            border.width: 1
            border.color: Tokens.setSeparator

            MouseArea {
                width: parent.width
                height: Tokens.setToolbarHeight - Tokens.setSidebarInset
                onPressed: root.startSystemMove()
            }

            Row {
                x: 14
                y: 14
                spacing: Tokens.setTrafficGap
                Traffic {
                    tint: "#ff5f57"
                    onClicked: root.visible = false
                }
                Traffic {
                    tint: "#febc2e"
                    onClicked: root.minimized = true
                }
                // System Settings does not zoom.
                Traffic {
                    tint: "#28c840"
                    live: false
                }
            }

            Column {
                x: 10
                y: Tokens.setToolbarHeight
                width: parent.width - 20
                spacing: 2

                Repeater {
                    model: root.items
                    delegate: Rectangle {
                        id: item
                        required property var modelData
                        readonly property bool selected: root.pane === item.modelData.id
                        width: parent.width
                        height: Tokens.setSidebarRowHeight
                        radius: 8
                        color: item.selected ? Tokens.accent : (area.containsMouse ? Tokens.setGroupFill : "transparent")

                        SettingsTile {
                            x: 6
                            anchors.verticalCenter: parent.verticalCenter
                            size: Tokens.setSidebarTile
                            glyph: item.modelData.glyph
                            tint: item.selected ? Qt.rgba(1, 1, 1, 0.22) : Tokens.setTileBlue
                        }
                        Text {
                            x: 6 + Tokens.setSidebarTile + 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: item.modelData.label
                            color: Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.setFontSize
                        }
                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.pane = item.modelData.id
                        }
                    }
                }
            }
        }

        // Pane title in the toolbar strip.
        Text {
            x: sidebar.x + sidebar.width + Tokens.setPadding
            height: Tokens.setToolbarHeight
            verticalAlignment: Text.AlignVCenter
            text: St.paneTitle(root.pane)
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setTitleSize
            font.weight: Font.Bold
        }

        Flickable {
            id: scroller
            x: sidebar.x + sidebar.width + Tokens.setPadding
            y: Tokens.setToolbarHeight
            width: parent.width - x - Tokens.setPadding
            height: parent.height - y
            contentHeight: (root.pane === "wifi" ? wifi.implicitHeight : bt.implicitHeight) + Tokens.setPadding
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            WifiPane {
                id: wifi
                width: scroller.width
                visible: root.pane === "wifi"
                active: root.visible && visible
                sheetHost: sheets
            }
            BluetoothPane {
                id: bt
                width: scroller.width
                visible: root.pane === "bluetooth"
                active: root.visible && visible
                sheetHost: sheets
            }
        }

        // Sheets cover the whole window.
        Item {
            id: sheets
            anchors.fill: parent
            z: 10
        }
    }
}
