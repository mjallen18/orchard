import QtQuick
import QtTest
import "../lib/settings.js" as St

TestCase {
    name: "Settings"

    function test_pane() {
        compare(St.pane("bluetooth"), "bluetooth");
        compare(St.pane("Wi-Fi"), "wifi");
        compare(St.pane("sound"), "sound");
        compare(St.pane("dock"), "desktop");
        compare(St.pane(""), "general");
        compare(St.pane("nope", "battery"), "battery");
        compare(St.paneTitle("bluetooth"), "Bluetooth");
        compare(St.paneTitle("desktop"), "Desktop & Dock");
        compare(St.paneIds().length, 17);
        compare(St.pane("Privacy & Security"), "privacy");
        compare(St.paneTitle("privacy"), "Privacy & Security");
        compare(St.pane("Date & Time"), "datetime");
        compare(St.pane("language-region"), "language");
        compare(St.paneTitle("language"), "Language & Region");
        compare(St.pane("Printers"), "printers");
        compare(St.paneTitle("printers"), "Printers");
        compare(St.pane("VPN"), "vpn");
        compare(St.pane("network"), "network");
        compare(St.paneTitle("network"), "Network");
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

    function test_storage() {
        var d = St.parseDf("1B-blocks        Avail\n334948851712 215805263872\n");
        compare(d, { size: 334948851712, avail: 215805263872 });
        compare(St.parseDf(""), null);
        compare(St.formatBytes(334948851712), "335 GB");
        compare(St.formatBytes(215805263872), "216 GB");
        compare(St.formatBytes(8166260736), "8.2 GB");
        compare(St.formatBytes(512), "512 bytes");
        compare(St.storageLabel(d), "216 GB available of 335 GB");
        compare(St.storageLabel(null), "—");
    }

    function test_nixosVersion() {
        var v = St.parseNixosVersion('{"nixosVersion":"27.05.20261203.106a27c","nixpkgsRevision":"106a27cc58e9502a6faeea413a0206a6d517c66b"}');
        compare(v, { version: "27.05", build: "2026-12-03", nixpkgs: "106a27cc58e9", configuration: "—" });
        compare(St.parseNixosVersion("nope").version, "—");
    }

    function test_battery() {
        compare(St.duration(3 * 3600 + 5 * 60), "3:05");
        compare(St.duration(0), "");
        compare(St.batteryStatus("full", false, 0, 0), "Fully Charged");
        compare(St.batteryStatus("charging", false, 0, 1800), "Charging, 0:30 until full");
        compare(St.batteryStatus("discharging", true, 7200, 0), "2:00 remaining");
        compare(St.batteryStatus("discharging", true, 0, 0), "On Battery");
        compare(St.batteryStatus("pending", false, 0, 0), "Not Charging");
        compare(St.batteryHealth(84), "Normal");
        compare(St.batteryHealth(70), "Service Recommended");
        compare(St.batteryHealth(0), "—");
    }

    function test_displayRows() {
        var r = St.displayRows('[{"name":"eDP-1","description":"Apple Computer Inc Apple Panel d0c4dcec","width":3456,"height":2234,"refreshRate":120.0,"scale":2},{"name":"DP-2","description":"Dell Inc. DELL U2720Q 1234abcd","width":3840,"height":2160,"refreshRate":59.997,"scale":1.5}]');
        compare(r.length, 2);
        compare(r[0].label, "Built-in Display");
        compare(r[0].resolution, "3456 \u00d7 2234");
        compare(r[0].looksLike, "1728 \u00d7 1117");
        compare(r[0].refresh, "120 Hz");
        compare(r[1].label, "Dell Inc. DELL U2720Q");
        compare(r[1].looksLike, "2560 \u00d7 1440");
        compare(St.displayRows("x"), []);
    }

    function test_sound() {
        compare(St.sliderVolume(0.5, false), 0.5);
        compare(St.sliderVolume(0.5, true), 0);
        compare(St.sliderVolume(1.4, false), 1);
        var rows = St.deviceRows([
            { id: 2, name: "bluez_output.AA", description: "AirPods Pro" },
            { id: 1, name: "alsa_output.platform-sound.HiFi", description: "Speakers" }
        ], 1, "output");
        compare(rows.map(function (r) { return r.label; }), ["AirPods Pro", "Speakers"]);
        compare(rows[0].type, "Bluetooth");
        compare(rows[1].selected, true);
        compare(rows[1].type, "Built-in");
    }

    function test_chip() {
        compare(St.chipFromDetail("16-inch, M2 Pro, 2023"), "Apple M2 Pro");
        compare(St.chipFromDetail("13-inch, M1, 2020"), "Apple M1");
        compare(St.chipFromDetail("Thinkpad"), "—");
    }
}
