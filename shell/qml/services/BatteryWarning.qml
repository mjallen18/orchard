import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "../lib/battery.js" as B

// Low Battery notifications at 10% and 5% while discharging, sent like any
// app's (notify-send) so they land in Notification Centre too.
Item {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool present: root.device !== null && root.device.ready && root.device.isPresent
    // Normalise whether the service reports 0..1 or 0..100.
    readonly property int percent: !root.present ? -1 : Math.round(root.device.percentage > 1 ? root.device.percentage : root.device.percentage * 100)
    readonly property bool discharging: root.present && root.device.state === UPowerDeviceState.Discharging
    property int warned: 101

    visible: false

    function check() {
        var r = B.lowBattery(root.percent, root.discharging, root.warned);
        root.warned = r.warned;
        if (!r.level)
            return;
        var w = B.warning(r.level);
        Quickshell.execDetached(["notify-send", "-a", "Battery", "-u", w.urgency, "-i", "battery-level-10-symbolic", w.title, w.body]);
    }

    onPercentChanged: root.check()
    onDischargingChanged: root.check()
    Component.onCompleted: root.check()
}
