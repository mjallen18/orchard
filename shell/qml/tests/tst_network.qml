import QtQuick
import QtTest
import "../lib/network.js" as N

TestCase {
    name: "network"

    readonly property string devText: "GENERAL.DEVICE:wlan0\nGENERAL.TYPE:wifi\nGENERAL.STATE:100 (connected)\nGENERAL.CONNECTION:Home\n"
        + "GENERAL.HWADDR:02:00:00:00:00:01\nIP4.ADDRESS[1]:192.0.2.10/24\nIP4.GATEWAY:192.0.2.1\nIP4.DNS[1]:192.0.2.1\nIP4.DNS[2]:192.0.2.2\n"
        + "IP6.ADDRESS[1]:2001:db8::10/64\nIP6.ADDRESS[2]:fe80::1/64\nIP6.GATEWAY:\n\n"
        + "GENERAL.DEVICE:lo\nGENERAL.TYPE:loopback\nGENERAL.STATE:100 (connected (externally))\nGENERAL.CONNECTION:lo\n"
        + "GENERAL.HWADDR:00:00:00:00:00:00\nIP4.ADDRESS[1]:127.0.0.1/8\nIP4.GATEWAY:\n\n"
        + "GENERAL.DEVICE:nebula0\nGENERAL.TYPE:tun\nGENERAL.STATE:100 (connected (externally))\nGENERAL.CONNECTION:nebula0\n"
        + "IP4.ADDRESS[1]:198.51.100.8/24\n\n"
        + "GENERAL.DEVICE:wg0\nGENERAL.TYPE:wireguard\nGENERAL.STATE:100 (connected)\nGENERAL.CONNECTION:Work WG\n"
        + "IP4.ADDRESS[1]:203.0.113.5/32\n\n"
        + "GENERAL.DEVICE:enp1s0\nGENERAL.TYPE:ethernet\nGENERAL.STATE:20 (unavailable)\nGENERAL.CONNECTION:--\n"
        + "GENERAL.HWADDR:02:00:00:00:00:02\n\n"
        + "GENERAL.DEVICE:02:00:00:00:00:03\nGENERAL.TYPE:bt\nGENERAL.STATE:30 (disconnected)\n"
    readonly property string conText: "Home:11111111-1111-1111-1111-111111111111:802-11-wireless:wlan0:yes\n"
        + "Work WG:22222222-2222-2222-2222-222222222222:wireguard:wg0:yes\n"
        + "Office\\: VPN:33333333-3333-3333-3333-333333333333:vpn::no\n"
        + "Cafe:44444444-4444-4444-4444-444444444444:802-11-wireless::no\n"

    function test_splitTerse() {
        compare(N.splitTerse("a:b\\:c:d\\\\e:"), ["a", "b:c", "d\\e", ""]);
        compare(N.splitTerse(""), [""]);
    }

    function test_parseDevices() {
        var ds = N.parseDevices(devText);
        compare(ds.length, 6);
        compare(ds[0].device, "wlan0");
        compare(ds[0].state, 100);
        compare(ds[0].ip4, ["192.0.2.10/24"]);
        compare(ds[0].dns, ["192.0.2.1", "192.0.2.2"]);
        compare(ds[0].ip6.length, 2);
        compare(ds[0].gateway6, "");
        compare(ds[4].connection, "");
        compare(ds[4].state, 20);
        compare(N.parseDevices(""), []);
    }

    function test_parseConnections() {
        var cs = N.parseConnections(conText);
        compare(cs.length, 4);
        compare(cs[2].name, "Office: VPN");
        compare(cs[2].active, false);
        compare(cs[1].device, "wg0");
        compare(N.parseConnections("garbage\n"), []);
    }

    function test_services() {
        var rows = N.services(N.parseDevices(devText), N.parseConnections(conText), ["nebula0"]);
        compare(rows.map(r => r.label), ["Wi-Fi", "Work WG", "Ethernet", "Office: VPN"]);
        compare(rows[0].status, "Connected");
        compare(rows[0].dot, "green");
        compare(rows[1].kind, "vpn");
        compare(rows[1].uuid, "22222222-2222-2222-2222-222222222222");
        compare(rows[2].status, "Cable Unplugged");
        compare(rows[2].dot, "red");
        compare(rows[3].connected, false);
        compare(rows[3].dev, null);
        // Without hiding, the nebula tun device is listed too.
        verify(N.services(N.parseDevices(devText), [], []).some(r => r.device === "nebula0"));
        compare(N.services([], [], []), []);
    }

    function test_status() {
        compare(N.statusFor("wifi", 20).label, "Off");
        compare(N.statusFor("wifi", 70).label, "Connecting…");
        compare(N.statusFor("ethernet", 30).dot, "red");
        compare(N.statusFor("vpn", 30).dot, "grey");
        compare(N.statusFor("ethernet", 10).label, "Not Managed");
    }

    function test_details() {
        compare(N.prefixToMask(24), "255.255.255.0");
        compare(N.prefixToMask(20), "255.255.240.0");
        compare(N.prefixToMask(32), "255.255.255.255");
        compare(N.prefixToMask(0), "0.0.0.0");
        compare(N.prefixToMask(33), "");
        var rows = N.detailRows(N.parseDevices(devText)[0]);
        var m = {};
        rows.forEach(r => m[r.label] = r.value);
        compare(m["IP address"], "192.0.2.10");
        compare(m["Subnet mask"], "255.255.255.0");
        compare(m["Router"], "192.0.2.1");
        compare(m["DNS servers"], "192.0.2.1, 192.0.2.2");
        compare(m["IPv6 address"], "2001:db8::10");
        compare(m["Hardware address"], "02:00:00:00:00:01");
        compare(m["Interface"], "wlan0");
        var lo = N.detailRows(N.parseDevices(devText)[1]);
        verify(!lo.some(r => r.label === "Hardware address"));
        compare(N.detailRows(null), []);
    }

    function test_args() {
        compare(N.toggleArgs("22222222-2222-2222-2222-222222222222", true),
                ["nmcli", "connection", "up", "uuid", "22222222-2222-2222-2222-222222222222"]);
        compare(N.toggleArgs("22222222-2222-2222-2222-222222222222", false)[2], "down");
        compare(N.toggleArgs("--help", true), []);
        compare(N.deviceArgs()[N.deviceArgs().length - 1], "show");
        compare(N.advancedArgs(), ["nm-connection-editor"]);
        compare(N.tileFor("ethernet").glyph, "ethernet");
        compare(N.tileFor("other").glyph, "network");
        compare(N.dotColor("green"), "#32d74b");
        compare(N.dotColor("grey"), "#8e8e93");
    }
}
