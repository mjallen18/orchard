import QtQuick
import QtTest
import "../lib/settings.js" as St

TestCase {
    name: "Settings"

    function test_pane() {
        compare(St.pane("bluetooth"), "bluetooth");
        compare(St.pane("WiFi"), "wifi");
        compare(St.pane(""), "wifi");
        compare(St.pane("sound"), "wifi");
        compare(St.paneTitle("bluetooth"), "Bluetooth");
        compare(St.paneTitle("x"), "Wi-Fi");
    }

    function test_parseDeviceShow() {
        compare(St.parseDeviceShow("IP4.ADDRESS[1]:192.168.1.23/24\nIP4.GATEWAY:192.168.1.1\n"), { ip: "192.168.1.23", router: "192.168.1.1" });
        compare(St.parseDeviceShow("IP4.GATEWAY:--\n"), { ip: "—", router: "—" });
        compare(St.parseDeviceShow(""), { ip: "—", router: "—" });
        // First address wins.
        compare(St.parseDeviceShow("IP4.ADDRESS[1]:10.0.0.2/8\nIP4.ADDRESS[2]:10.0.0.3/8").ip, "10.0.0.2");
    }

    function test_autoconnect() {
        compare(St.parseAutoconnect("connection.autoconnect:yes\n"), true);
        compare(St.parseAutoconnect("connection.autoconnect:no"), false);
        compare(St.parseAutoconnect("Error: no such connection"), null);
        compare(St.autoconnectSetArgs("Café; rm -rf", false), ["nmcli", "connection", "modify", "id", "Café; rm -rf", "connection.autoconnect", "no"]);
        compare(St.autoconnectSetArgs("", true), []);
        compare(St.autoconnectReadArgs("Home"), ["nmcli", "-t", "-f", "connection.autoconnect", "connection", "show", "id", "Home"]);
        compare(St.detailsArgs(""), []);
        compare(St.detailsArgs("wlan0"), ["nmcli", "-t", "-f", "IP4.ADDRESS,IP4.GATEWAY", "device", "show", "wlan0"]);
    }

    function test_hiddenJoin() {
        compare(St.hiddenJoinArgs("  Secret Lab "), ["nmcli", "--ask", "device", "wifi", "connect", "Secret Lab", "hidden", "yes"]);
        compare(St.hiddenJoinArgs("   "), []);
    }

    function test_btSections() {
        var s = St.btSections([
            { name: "Mouse", address: "AA:AA:AA:AA:AA:01", paired: true, connected: false },
            { name: "AirPods", address: "AA:AA:AA:AA:AA:02", paired: true, connected: true },
            { name: "Keyboard", address: "AA:AA:AA:AA:AA:03", paired: true, connected: false },
            { name: "Speaker", address: "AA:AA:AA:AA:AA:04", paired: false },
            { name: "AA-AA-AA-AA-AA-05", address: "AA:AA:AA:AA:AA:05", paired: false },
            { name: "", address: "AA:AA:AA:AA:AA:06", paired: false },
            { name: "Phone", address: "AA:AA:AA:AA:AA:07", paired: false }
        ]);
        compare(s.mine.map(function (d) { return d.name; }), ["AirPods", "Keyboard", "Mouse"]);
        compare(s.nearby.map(function (d) { return d.name; }), ["Phone", "Speaker"]);
        compare(St.btSections(null), { mine: [], nearby: [] });
    }

    function test_btStatus() {
        compare(St.btStatus({ paired: true, connected: true }), "Connected");
        compare(St.btStatus({ paired: true, connected: false }), "Not Connected");
        compare(St.btStatus({ paired: false, pairing: true }), "Pairing…");
        compare(St.btStatus({ paired: true, state: "connecting" }), "Connecting…");
        compare(St.btStatus({ paired: false }), "");
        compare(St.btStatus(null), "");
    }

    function test_batteryAndIcons() {
        compare(St.batteryLabel(0.8), "80%");
        compare(St.batteryLabel(1.2), "100%");
        compare(St.batteryLabel(-1), "");
        compare(St.batteryLabel(undefined), "");
        compare(St.deviceSlot("audio-headset"), "output-headset");
        compare(St.deviceSlot("audio-headphones"), "output-headphones");
        compare(St.deviceSlot("input-mouse"), "");
        compare(St.deviceSlot(""), "bluetooth-on");
    }
}
