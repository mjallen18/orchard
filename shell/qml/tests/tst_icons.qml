import QtQuick
import QtTest
import "../lib/icons.js" as I

TestCase {
    name: "icons"

    function test_wifiIconOff() {
        compare(I.wifiIcon(false, false, 0), "wifi-off");
    }

    function test_wifiBuckets() {
        compare(I.wifiIcon(true, true, 0.1), "wifi-1");
        compare(I.wifiIcon(true, true, 0.4), "wifi-2");
        compare(I.wifiIcon(true, true, 0.8), "wifi-3");
        compare(I.wifiIcon(true, false, 0), "wifi-disconnected");
    }

    function test_batteryUnknownHidden() {
        verify(I.batteryIcon(null, false) === null);
        compare(I.batteryIcon(0.05, false), "battery-low");
        compare(I.batteryIcon(0.5, true), "battery-charging");
        compare(I.batteryIcon(1.0, false), "battery-full");
    }

    function test_volume() {
        compare(I.volumeIcon(0, false), "speaker-0");
        compare(I.volumeIcon(0.5, false), "speaker-2");
        compare(I.volumeIcon(1, false), "speaker-3");
        compare(I.volumeIcon(0.7, true), "speaker-muted");
    }

    function test_bluetooth() {
        compare(I.bluetoothIcon(false, false, false), "bluetooth-unavailable");
        compare(I.bluetoothIcon(true, false, false), "bluetooth-off");
        compare(I.bluetoothIcon(true, true, false), "bluetooth-on");
        compare(I.bluetoothIcon(true, true, true), "bluetooth-connected");
    }
}
