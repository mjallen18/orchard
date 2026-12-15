pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Networking
import ".."
import "../services"
import "../lib/icons.js" as Icons
import "../lib/menu.js" as M

// Right side of the bar, laid out right to left from the edge so it always
// ends at the screen edge; it lives entirely right of the notch.
Item {
    id: root

    // Width available between the notch and the right padding; tray extras
    // that would not fit are hidden (macOS behaviour).
    property real maxWidth: 0
    signal controlCentreRequested
    signal notificationCentreRequested
    property bool recording: false
    signal stopRecordingRequested
    property bool notificationCentreOpen: false
    // Clicking the Wi-Fi or Bluetooth glyph opens that list ("wifi" / "bluetooth").
    signal pickerRequested(string name)
    // A tray item's menu, opened by Bar's TrayMenu; x is the item's left edge
    // in window coordinates.
    signal trayMenuRequested(var item, real x)
    // The tray item whose menu is open (highlighted), or null.
    property var openTrayItem: null
    property bool controlCentreOpen: false
    property bool focusOn: false
    property bool caffeineOn: false
    // The shared VPN service (services/Vpn.qml): its glyph shows while a
    // network is connected, as macOS's VPN status item.
    property var vpn: null
    readonly property bool vpnShown: root.vpn !== null && root.vpn.anyConnected
    property color fg: Tokens.textPrimary
    property color hover: Tokens.hoverFill

    // Tray items the bar's own glyphs replace. The applets keep running: they
    // are NetworkManager's secret agent and blueman's device manager (its
    // pairing agent is off: the shell's orchard-bt-agent pairs).
    readonly property var replacedTrayIds: ["nm-applet", "blueman"]

    readonly property real slot: Tokens.iconSize + Tokens.itemSpacing
    // bluetooth, battery, wifi, control centre, plus the Focus moon and the
    // VPN glyph while shown
    // Apps using the microphone, camera or screen (dots after Control Centre).
    Privacy {
        id: privacy
    }
    readonly property int fixedItems: 4 + (focusOn ? 1 : 0) + (caffeineOn ? 1 : 0) + (vpnShown ? 1 : 0) + (privacy.any ? 1 : 0) + (recording ? 1 : 0)
    readonly property int trayShown: Math.max(0,
        Math.floor((maxWidth - clock.implicitWidth - Tokens.itemSpacing - fixedItems * slot) / slot))

    // Battery: displayDevice only describes a battery when one is present.
    readonly property var battery: UPower.displayDevice
    readonly property real batteryFraction: {
        if (!battery || !battery.ready || !battery.isPresent)
            return -1;
        // Normalise whether the service reports 0..1 or 0..100.
        return battery.percentage > 1 ? battery.percentage / 100 : battery.percentage;
    }
    // null when there is no battery (the lib returns null for a negative fraction).
    readonly property var batteryName: Icons.batteryIcon(
        batteryFraction < 0 ? null : batteryFraction,
        battery ? (battery.state === UPowerDeviceState.Charging
                   || battery.state === UPowerDeviceState.FullyCharged) : false)

    // services/BluetoothDevices (shell.qml).
    property var bt: null
    property var prefs: null

    // services/Wifi (shell.qml).
    property var wifi: null

    implicitWidth: row.implicitWidth
    implicitHeight: Tokens.barHeight

    Row {
        id: row
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.itemSpacing

        Repeater {
            model: SystemTray.items

            delegate: Item {
                id: trayItem
                required property var modelData
                required property int index

                visible: index < root.trayShown
                         && root.replacedTrayIds.indexOf(trayItem.modelData.id) === -1
                width: visible ? Tokens.iconSize : 0
                height: Tokens.iconSize
                readonly property bool menuOpen: root.openTrayItem === trayItem.modelData

                // Same capsule as the Control Centre glyph, while hovered or
                // while the item's menu is open.
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width + Tokens.barItemPaddingX * 2 + 6
                    height: Tokens.barItemHeight
                    radius: height / 2
                    color: trayItem.menuOpen || trayMouse.containsMouse ? root.hover : "transparent"
                    border.width: trayItem.menuOpen ? 1 : 0
                    border.color: Tokens.ccRim
                }

                Glyph {
                    anchors.fill: parent
                    source: trayItem.modelData.icon
                    // Like macOS menu-bar extras: template (symbolic) icons
                    // follow the bar's text colour, colour icons stay as-is.
                    recolor: String(trayItem.modelData.icon).indexOf("symbolic") !== -1
                    color: root.fg
                }

                MouseArea {
                    id: trayMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: mouse => {
                        var button = mouse.button === Qt.MiddleButton ? "middle"
                            : mouse.button === Qt.RightButton ? "right" : "left";
                        var action = M.trayClick(button, trayItem.modelData.hasMenu);
                        if (action === "menu")
                            root.trayMenuRequested(trayItem.modelData, trayItem.mapToItem(null, 0, 0).x);
                        else if (action === "secondary")
                            trayItem.modelData.secondaryActivate();
                        else
                            trayItem.modelData.activate();
                    }
                }
            }
        }

        Glyph {
            visible: root.bt !== null && root.bt.present
            name: Icons.bluetoothIcon(true, root.bt !== null && root.bt.on,
                root.bt !== null && root.bt.connectedNames.length > 0)
            color: root.fg
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                onClicked: root.pickerRequested("bluetooth")
            }
        }

        BatteryGlyph {
            anchors.verticalCenter: parent.verticalCenter
            color: root.fg
            visible: root.batteryName !== null
            fraction: Math.max(0, root.batteryFraction)
            charging: root.batteryName === "battery-charging"
        }

        // A VPN is connected; a click opens System Settings > VPN.
        Glyph {
            visible: root.vpnShown
            name: "vpn"
            color: root.fg
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                onClicked: Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", "vpn"])
            }
        }

        // Caffeine is keeping the screen awake.
        Glyph {
            visible: root.caffeineOn
            name: "caffeine"
            color: root.fg
        }

        // Focus is on (Do Not Disturb).
        Glyph {
            visible: root.focusOn
            name: "focus"
            color: root.fg
        }

        Glyph {
            visible: root.wifi !== null && root.wifi.present
            name: Icons.wifiIcon(Networking.wifiEnabled, root.wifi !== null && root.wifi.connected, root.wifi ? root.wifi.strength : 0)
            color: root.fg
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                onClicked: root.pickerRequested("wifi")
            }
        }

        // Opens the Control Centre (Bar relays the signal to shell.qml).
        // macOS 26 puts a glass capsule behind the button while the panel is open.
        Item {
            width: Tokens.iconSize
            height: Tokens.iconSize
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                anchors.centerIn: parent
                width: parent.width + Tokens.barItemPaddingX * 2 + 6
                height: Tokens.barItemHeight
                radius: height / 2
                color: root.controlCentreOpen || ccMouse.containsMouse ? root.hover : "transparent"
                border.width: root.controlCentreOpen ? 1 : 0
                border.color: Tokens.ccRim
            }
            Glyph {
                anchors.fill: parent
                name: "control-centre"
                color: root.fg
            }
            MouseArea {
                id: ccMouse
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                onClicked: root.controlCentreRequested()
            }
        }

        // Privacy: orange while an app has the microphone open, green the
        // camera, purple the screen, as macOS marks them.
        Row {
            id: privacyDots
            visible: privacy.any
            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.privacyDotGap
            HoverHandler {
                id: dotsHover
                margin: 6
            }
            Repeater {
                model: [
                    { on: privacy.mic, color: Tokens.privacyMic },
                    { on: privacy.camera, color: Tokens.privacyCamera },
                    { on: privacy.screen, color: Tokens.privacyScreen }
                ]
                delegate: Rectangle {
                    required property var modelData
                    visible: modelData.on
                    width: Tokens.privacyDotSize
                    height: width
                    radius: width / 2
                    color: modelData.color
                }
            }
        }

        // A screen recording is running: a red stop button, as macOS shows.
        Rectangle {
            visible: root.recording
            anchors.verticalCenter: parent.verticalCenter
            width: Tokens.iconSize
            height: width
            radius: width / 2
            color: "#ff3b30"
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.38
                height: width
                radius: 2
                color: "white"
            }
            MouseArea {
                anchors.fill: parent
                onClicked: root.stopRecordingRequested()
            }
        }

        Clock {
            id: clock
            prefs: root.prefs
            anchors.verticalCenter: parent.verticalCenter
            color: root.fg

            // Same capsule as the Control Centre glyph while the panel is open.
            Rectangle {
                z: -1
                anchors.centerIn: parent
                width: parent.width + Tokens.barItemPaddingX * 2
                height: Tokens.barItemHeight
                radius: height / 2
                color: root.notificationCentreOpen || clockMouse.containsMouse ? root.hover : "transparent"
                border.width: root.notificationCentreOpen ? 1 : 0
                border.color: Tokens.ccRim
            }
            MouseArea {
                id: clockMouse
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                onClicked: root.notificationCentreRequested()
            }
        }
    }

    // Which apps are behind the dots: a small blurred label under the bar
    // after the pointer rests on them. A layer-shell window, as the bar's
    // menus, because the bar window would clip it; it takes no input.
    Timer {
        id: tipDelay
        interval: Tokens.dockTooltipDelayMs
        running: dotsHover.hovered && privacy.any
    }
    PanelWindow {
        id: privacyTip
        // qmllint disable missing-property
        screen: root.QsWindow.window ? root.QsWindow.window.screen : null
        // qmllint enable missing-property
        visible: dotsHover.hovered && !tipDelay.running && privacy.any && privacy.summary !== ""
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "orchard-menu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
        anchors {
            top: true
            left: true
        }
        // qmllint disable missing-property
        margins {
            top: Tokens.barHeight + Tokens.menuTopGap
            left: Math.max(0, privacyDots.mapToItem(null, 0, 0).x + privacyDots.width / 2 - privacyTip.implicitWidth / 2)
        }
        // qmllint enable missing-property
        implicitWidth: tipText.implicitWidth + Tokens.dockTooltipPadX * 2
        implicitHeight: tipText.implicitHeight + Tokens.dockTooltipPadX

        Rectangle {
            anchors.fill: parent
            color: Tokens.menuTint
            border.width: 1
            border.color: Tokens.ccRim
            radius: Tokens.menuRadius
            Text {
                id: tipText
                anchors.centerIn: parent
                text: privacy.summary
                horizontalAlignment: Text.AlignLeft
                color: Tokens.textPrimary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.panelFontSize
            }
        }
    }
}
