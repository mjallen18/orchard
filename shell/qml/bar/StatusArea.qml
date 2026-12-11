pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Networking
import Quickshell.Bluetooth
import ".."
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
    readonly property int fixedItems: 4 + (focusOn ? 1 : 0) + (vpnShown ? 1 : 0)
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

    // Bluetooth: the default adapter and whether anything is connected.
    readonly property var adapter: Bluetooth.defaultAdapter
    property bool btAnyConnected: false
    function refreshBluetooth() {
        var any = false;
        if (root.adapter) {
            // qmllint disable missing-property
            var devs = root.adapter.devices.values;
            // qmllint enable missing-property
            for (var i = 0; i < devs.length; i++)
                any = any || devs[i].connected;
        }
        btAnyConnected = any;
    }
    onAdapterChanged: refreshBluetooth()
    Connections {
        target: root.adapter ? root.adapter.devices : null
        function onValuesChanged() { root.refreshBluetooth(); }
    }
    Instantiator {
        model: root.adapter ? root.adapter.devices : null
        delegate: QtObject {
            required property var modelData
            readonly property bool c: modelData.connected
            onCChanged: root.refreshBluetooth()
        }
    }

    // Wi-Fi: first Wi-Fi device; strength of its connected network.
    property var wifiDevice: null
    property bool wifiConnected: false
    property real wifiStrength: 0

    function refreshWifi() {
        var dev = null;
        // The linter cannot resolve ObjectModel.values on this model type.
        // qmllint disable missing-property
        var devs = Networking.devices.values;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi) {
                dev = devs[i];
                break;
            }
        }
        wifiDevice = dev;
        var strength = 0;
        var connected = false;
        if (dev) {
            var nets = dev.networks.values;
            // qmllint enable missing-property
            for (var j = 0; j < nets.length; j++) {
                if (nets[j].connected) {
                    connected = true;
                    strength = Math.max(strength, nets[j].signalStrength);
                }
            }
        }
        wifiConnected = connected;
        wifiStrength = strength;
    }

    Component.onCompleted: {
        refreshWifi();
        refreshBluetooth();
    }

    Connections {
        target: Networking.devices
        function onValuesChanged() { root.refreshWifi(); }
    }

    // One watcher per network of the Wi-Fi device so state changes refresh.
    Instantiator {
        model: root.wifiDevice ? root.wifiDevice.networks : null
        delegate: QtObject {
            id: watcher
            required property var modelData
            readonly property bool c: modelData.connected
            readonly property real s: modelData.signalStrength
            onCChanged: root.refreshWifi()
            onSChanged: root.refreshWifi()
        }
    }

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
            visible: root.adapter !== null
            name: Icons.bluetoothIcon(true, root.adapter ? root.adapter.enabled : false, root.btAnyConnected)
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

        // Focus is on (Do Not Disturb).
        Glyph {
            visible: root.focusOn
            name: "focus"
            color: root.fg
        }

        Glyph {
            visible: root.wifiDevice !== null
            name: Icons.wifiIcon(Networking.wifiEnabled, root.wifiConnected, root.wifiStrength)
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

        Clock {
            id: clock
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
}
