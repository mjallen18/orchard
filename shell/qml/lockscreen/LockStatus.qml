pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import Quickshell.Networking
import ".."
import "../bar"
import "../lib/icons.js" as Icons

// Battery percentage and Wi-Fi glyph for the lock and login screens, using the
// bar's icon mapping. Each part hides when its source is unavailable.
Row {
    id: root

    property color fg: Tokens.textPrimary

    spacing: Tokens.itemSpacing

    readonly property var battery: UPower.displayDevice
    readonly property real batteryFraction: {
        if (!battery || !battery.ready || !battery.isPresent)
            return -1;
        return battery.percentage > 1 ? battery.percentage / 100 : battery.percentage;
    }
    readonly property bool charging: battery ? (battery.state === UPowerDeviceState.Charging
                                                || battery.state === UPowerDeviceState.FullyCharged) : false
    readonly property var batteryName: Icons.batteryIcon(batteryFraction < 0 ? null : batteryFraction, charging)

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

    Component.onCompleted: refreshWifi()

    Connections {
        target: Networking.devices
        function onValuesChanged() { root.refreshWifi(); }
    }

    Instantiator {
        model: root.wifiDevice ? root.wifiDevice.networks : null
        delegate: QtObject {
            required property var modelData
            readonly property bool c: modelData.connected
            readonly property real s: modelData.signalStrength
            onCChanged: root.refreshWifi()
            onSChanged: root.refreshWifi()
        }
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.batteryFraction >= 0
        text: Math.round(root.batteryFraction * 100) + "%"
        color: root.fg
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.lockNameFont
        font.weight: Font.DemiBold
    }

    BatteryGlyph {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.batteryName !== null
        color: root.fg
        fraction: Math.max(0, root.batteryFraction)
        charging: root.batteryName === "battery-charging"
    }

    Glyph {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.wifiDevice !== null
        name: Icons.wifiIcon(Networking.wifiEnabled, root.wifiConnected, root.wifiStrength)
        color: root.fg
    }
}
