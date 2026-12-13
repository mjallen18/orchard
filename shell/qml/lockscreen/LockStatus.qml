pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import Quickshell.Networking
import ".."
import "../bar"
import "../services"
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

    // The lock screen is its own process, so it has its own Wi-Fi service.
    Wifi {
        id: wifi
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
        visible: wifi.present
        name: Icons.wifiIcon(Networking.wifiEnabled, wifi.connected, wifi.strength)
        color: root.fg
    }
}
