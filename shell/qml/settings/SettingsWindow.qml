pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../lib/settings.js" as St

// System Settings: an ordinary app window (Hyprland sees class org.quickshell,
// title "System Settings"), with macOS 27's floating sidebar and its panes.
// Only the shown pane exists (a Loader), so a pane's scans, processes and
// pollers run only while it is on screen. The window draws its own traffic
// lights and drags by its empty top area.
FloatingWindow {
    id: root

    property string pane: "general"
    // Services the Desktop & Dock pane edits (shell.qml passes them in).
    property var prefs: null
    property var focusState: null
    property var notifications: null
    property var dockState: null
    property var desktopState: null
    property var autoBrightness: null
    property var vpn: null
    property var printers: null
    property var wifi: null
    property var bt: null
    property var btAgent: null
    // The VPN pane is on screen: the VPN service polls for it.
    readonly property bool vpnShown: root.visible && root.pane === "vpn"
    // The Printers pane is on screen: the Printers service polls for it.
    readonly property bool printersShown: root.visible && root.pane === "printers"
    // The Wi-Fi pane is on screen: the Wi-Fi service lists and scans for it.
    readonly property bool wifiShown: root.visible && root.pane === "wifi"
    // The Bluetooth pane is on screen: the adapter scans and is discoverable.
    readonly property bool bluetoothShown: root.visible && root.pane === "bluetooth"

    function show(name) {
        root.pane = St.pane(name, root.pane);
        if (root.visible) {
            // Already open: bring it forward.
            HyprActions.run([["focus", "title:^System Settings$"]]);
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


    component Traffic: Rectangle {
        id: light
        property color tint: "#ff5f57"
        property bool live: true
        signal clicked
        width: Tokens.setTrafficSize
        height: Tokens.setTrafficSize
        radius: width / 2
        color: light.live ? light.tint : Tokens.setTrafficOff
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

            // Scrolls when the window is shorter than the list.
            Flickable {
                id: sidebarScroll
                x: 10
                y: Tokens.setToolbarHeight
                width: parent.width - 20
                height: parent.height - Tokens.setToolbarHeight - 8
                contentHeight: sidebarList.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                Column {
                    id: sidebarList
                    width: sidebarScroll.width
                    spacing: 14

                    Repeater {
                        model: St.SIDEBAR
                        delegate: Column {
                            id: group
                            required property var modelData
                            width: parent.width
                            spacing: 2

                            Repeater {
                                model: group.modelData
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
                                        tint: item.modelData.tint
                                    }
                                    Text {
                                        x: 6 + Tokens.setSidebarTile + 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: item.modelData.label
                                        color: item.selected ? Tokens.textOnAccent : Tokens.textPrimary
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
                }
            }
            ScrollThumb {
                target: sidebarScroll
                x: sidebar.width - width - 3
                y: sidebarScroll.y
                height: sidebarScroll.height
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
            contentHeight: paneLoader.implicitHeight + Tokens.setPadding
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Loader {
                id: paneLoader
                width: scroller.width
                active: root.visible
                // A fresh pane starts at the top.
                onLoaded: scroller.contentY = 0
                sourceComponent: ({
                        wifi: wifiPane,
                        bluetooth: bluetoothPane,
                        network: networkPane,
                        vpn: vpnPane,
                        battery: batteryPane,
                        general: generalPane,
                        appearance: appearancePane,
                        desktop: desktopPane,
                        displays: displaysPane,
                        keyboard: keyboardPane,
                        trackpad: trackpadPane,
                        notifications: notificationsPane,
                        printers: printersPane,
                        datetime: dateTimePane,
                        language: languagePane,
                        privacy: privacyPane,
                        sound: soundPane
                    })[root.pane] || generalPane
            }
        }
        ScrollThumb {
            target: scroller
            x: scroller.x + scroller.width + Tokens.setPadding - width - 2
            y: scroller.y
            height: scroller.height
        }

        Component {
            id: wifiPane
            WifiPane {
                active: true
                wifi: root.wifi
                sheetHost: sheets
            }
        }
        Component {
            id: bluetoothPane
            BluetoothPane {
                active: true
                bt: root.bt
                sheetHost: sheets
                agent: root.btAgent
            }
        }
        Component {
            id: networkPane
            NetworkPane {
                active: true
                sheetHost: sheets
            }
        }
        Component {
            id: vpnPane
            VpnPane {
                active: true
                sheetHost: sheets
                vpn: root.vpn
            }
        }
        Component {
            id: dateTimePane
            DateTimePane {
                active: true
                sheetHost: sheets
                prefs: root.prefs
            }
        }
        Component {
            id: privacyPane
            PrivacyPane {
                active: true
                sheetHost: sheets
                prefs: root.prefs
            }
        }
        Component {
            id: languagePane
            LanguagePane {
                active: true
                sheetHost: sheets
                prefs: root.prefs
            }
        }
        Component {
            id: printersPane
            PrintersPane {
                active: true
                sheetHost: sheets
                printers: root.printers
            }
        }
        Component {
            id: notificationsPane
            NotificationsPane {
                prefs: root.prefs
                focusState: root.focusState
                notifications: root.notifications
            }
        }
        Component {
            id: batteryPane
            BatteryPane {
                active: true
                sheetHost: sheets
                prefs: root.prefs
            }
        }
        Component {
            id: generalPane
            GeneralPane {
                active: true
                sheetHost: sheets
                prefs: root.prefs
            }
        }
        Component {
            id: desktopPane
            DesktopPane {
                active: true
                sheetHost: sheets
                dockState: root.dockState
                desktopState: root.desktopState
                prefs: root.prefs
            }
        }
        Component {
            id: appearancePane
            AppearancePane {
                active: true
                sheetHost: sheets
                prefs: root.prefs
            }
        }
        Component {
            id: keyboardPane
            KeyboardPane {
                active: true
                sheetHost: sheets
                prefs: root.prefs
            }
        }
        Component {
            id: trackpadPane
            TrackpadPane {
                active: true
                sheetHost: sheets
                prefs: root.prefs
            }
        }
        Component {
            id: displaysPane
            DisplaysPane {
                active: true
                sheetHost: sheets
                autoBrightness: root.autoBrightness
                prefs: root.prefs
            }
        }
        Component {
            id: soundPane
            SoundPane {
                active: true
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
