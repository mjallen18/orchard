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
        compare(N.tileFor("ethernet").glyph, "ethernet");
        compare(N.tileFor("other").glyph, "network");
        compare(N.dotColor("green"), "#32d74b");
        compare(N.dotColor("grey"), "#8e8e93");
    }

    readonly property string wifiSettings: "connection.id:Home\nconnection.uuid:11111111-1111-1111-1111-111111111111\n"
        + "connection.type:802-11-wireless\nconnection.autoconnect:yes\n802-11-wireless.mtu:auto\n"
        + "802-11-wireless.cloned-mac-address:--\nipv4.method:auto\nipv4.dns:--\nipv4.dns-search:--\n"
        + "ipv4.addresses:--\nipv4.gateway:--\nipv6.method:auto\nipv6.dns:--\n"

    function form() {
        return N.formFrom(N.parseSettings(wifiSettings));
    }
    function withChange(k, v) {
        var f = form();
        f[k] = v;
        return f;
    }

    function test_formFrom() {
        var f = form();
        compare(f.type, "802-11-wireless");
        compare(f.hw, "802-11-wireless");
        compare(f.ipv4Mode, "dhcp");
        compare(f.ipv6Mode, "auto");
        compare(f.dns, []);
        compare(f.mtu, "");
        compare(f.mac, "");
        verify(f.autoconnect);
        var m = N.formFrom(N.parseSettings("connection.type:802-3-ethernet\nipv4.method:manual\n"
            + "ipv4.addresses:192.0.2.10/24, 192.0.2.11/24\nipv4.gateway:192.0.2.1\nipv4.dns:192.0.2.53\n"
            + "ipv6.dns:2001:db8::53\nipv4.dns-search:example.org\nipv6.method:disabled\n802-3-ethernet.mtu:1400\n"
            + "802-3-ethernet.cloned-mac-address:stable\nconnection.autoconnect:no\n"));
        compare(m.ipv4Mode, "manual");
        compare(m.ip, "192.0.2.10");
        compare(m.mask, "255.255.255.0");
        compare(m.router, "192.0.2.1");
        compare(m.dns, ["192.0.2.53", "2001:db8::53"]);
        compare(m.search, ["example.org"]);
        compare(m.ipv6Mode, "off");
        compare(m.mtu, "1400");
        compare(m.mac, "stable");
        verify(!m.autoconnect);
        compare(N.formFrom(N.parseSettings("ipv4.method:auto\nipv4.addresses:192.0.2.9/24\n")).ipv4Mode, "dhcp-manual");
        compare(N.formFrom(N.parseSettings("ipv4.method:shared\n")).ipv4Mode, "shared");
        compare(N.formFrom(N.parseSettings("connection.type:wireguard\n")).hw, "");
    }

    function test_validators() {
        verify(N.validIPv4("192.0.2.1"));
        verify(!N.validIPv4("192.0.2.256"));
        verify(!N.validIPv4("192.0.2"));
        verify(!N.validIPv4("01.2.3.4"));
        verify(N.validIPv6("2001:db8::1"));
        verify(N.validIPv6("::1"));
        verify(!N.validIPv6("2001:db8::1::2"));
        verify(!N.validIPv6("hello"));
        verify(N.validDomain("example.org"));
        verify(N.validDomain("lan"));
        verify(!N.validDomain("-bad.org"));
        verify(!N.validDomain("a b"));
        compare(N.maskToPrefix("255.255.255.0"), 24);
        compare(N.maskToPrefix("255.255.240.0"), 20);
        compare(N.maskToPrefix("255.255.255.255"), 32);
        compare(N.maskToPrefix("/16"), 16);
        compare(N.maskToPrefix("24"), 24);
        compare(N.maskToPrefix("255.0.255.0"), -1);
        compare(N.maskToPrefix("40"), -1);
        verify(N.validMtu(""));
        verify(N.validMtu("1500"));
        verify(!N.validMtu("100"));
        verify(!N.validMtu("15o0"));
        verify(N.validMac("02:00:00:00:00:01"));
        verify(!N.validMac("02:00:00:00:00"));
    }

    function test_validate() {
        compare(N.validate(form()), null);
        var f = withChange("ipv4Mode", "manual");
        compare(N.validate(f).field, "ip");
        f.ip = "192.0.2.10";
        compare(N.validate(f).field, "mask");
        f.mask = "255.255.255.0";
        compare(N.validate(f), null);
        f.router = "nope";
        compare(N.validate(f).field, "router");
        compare(N.validate(withChange("dns", ["192.0.2.53", "x"])).field, "dns");
        compare(N.validate(withChange("search", ["bad domain"])).field, "search");
        compare(N.validate(withChange("mtu", "50")).field, "mtu");
        compare(N.validate(withChange("mac", "stable")), null);
        compare(N.validate(withChange("mac", "zz")).field, "mac");
    }

    function test_modifyArgs() {
        var u = "11111111-1111-1111-1111-111111111111";
        var head = ["nmcli", "connection", "modify", "uuid", u];
        compare(N.modifyArgs(form(), form()), []);
        var f = withChange("ipv4Mode", "manual");
        f.ip = "192.0.2.10";
        f.mask = "255.255.255.0";
        f.router = "192.0.2.1";
        compare(N.modifyArgs(form(), f), head.concat(["ipv4.method", "manual", "ipv4.addresses", "192.0.2.10/24", "ipv4.gateway", "192.0.2.1"]));
        var g = withChange("ipv4Mode", "dhcp-manual");
        g.ip = "192.0.2.10";
        g.mask = "24";
        compare(N.modifyArgs(form(), g), head.concat(["ipv4.method", "auto", "ipv4.addresses", "192.0.2.10/24", "ipv4.gateway", ""]));
        compare(N.modifyArgs(form(), withChange("ipv4Mode", "off")), head.concat(["ipv4.method", "disabled", "ipv4.addresses", "", "ipv4.gateway", ""]));
        compare(N.modifyArgs(form(), withChange("ipv6Mode", "off")), head.concat(["ipv6.method", "disabled"]));
        compare(N.modifyArgs(form(), withChange("dns", ["192.0.2.53", "2001:db8::53"])),
                head.concat(["ipv4.dns", "192.0.2.53", "ipv6.dns", "2001:db8::53"]));
        compare(N.modifyArgs(form(), withChange("search", ["a.example", "b.example"])), head.concat(["ipv4.dns-search", "a.example,b.example"]));
        compare(N.modifyArgs(form(), withChange("mtu", "1400")), head.concat(["802-11-wireless.mtu", "1400"]));
        compare(N.modifyArgs(withChange("mtu", "1400"), form()), head.concat(["802-11-wireless.mtu", "0"]));
        compare(N.modifyArgs(form(), withChange("mac", "random")), head.concat(["802-11-wireless.cloned-mac-address", "random"]));
        compare(N.modifyArgs(form(), withChange("autoconnect", false)), head.concat(["connection.autoconnect", "no"]));
        var bad = withChange("autoconnect", false);
        bad.uuid = "nope";
        compare(N.modifyArgs(form(), bad), []);
    }

    function test_editingArgs() {
        var u = "11111111-1111-1111-1111-111111111111";
        compare(N.settingsArgs(u), ["nmcli", "-t", "connection", "show", "uuid", u]);
        compare(N.settingsArgs("x"), []);
        compare(N.deleteArgs(u), ["nmcli", "connection", "delete", "uuid", u]);
        compare(N.reapplyArgs("wlan0"), ["nmcli", "device", "reapply", "wlan0"]);
        compare(N.reapplyArgs("-x y"), []);
        compare(N.importType("/home/a/Downloads/wg0.conf"), "wireguard");
        compare(N.importType("/home/a/office.OVPN"), "openvpn");
        compare(N.importType("/home/a/notes.txt"), "");
        compare(N.importArgs("/home/a/wg0.conf"), ["nmcli", "connection", "import", "type", "wireguard", "file", "/home/a/wg0.conf"]);
        compare(N.importArgs("wg0.conf"), []);
        compare(N.importArgs("/home/a/x\n.conf"), []);
    }

    function test_sheetModel() {
        compare(N.sections({ kind: "wifi" }, true).map(s => s.label), ["Wi-Fi", "TCP/IP", "DNS", "Hardware"]);
        compare(N.sections({ kind: "vpn" }, true).map(s => s.label), ["VPN", "TCP/IP", "DNS"]);
        compare(N.sections({ kind: "ethernet" }, false).map(s => s.id), ["general"]);
        compare(N.labelFor(N.IPV4_MODES, "manual"), "Manually");
        compare(N.modesWith(N.IPV4_MODES, "shared", "Shared").length, 5);
        compare(N.modesWith(N.IPV4_MODES, "dhcp").length, 4);
        var conns = N.parseConnections(conText);
        compare(N.editableUuid({ uuid: "", connection: "Home", kind: "wifi" }, conns), "11111111-1111-1111-1111-111111111111");
        compare(N.editableUuid({ uuid: "22222222-2222-2222-2222-222222222222", kind: "vpn" }, conns), "22222222-2222-2222-2222-222222222222");
        compare(N.editableUuid({ uuid: "", connection: "", kind: "ethernet" }, conns), "");
        compare(N.editableUuid({ uuid: "", connection: "", kind: "ethernet" },
            conns.concat([{ name: "Wired", uuid: "55555555-5555-5555-5555-555555555555", type: "802-3-ethernet" }])),
            "55555555-5555-5555-5555-555555555555");
        compare(N.editableUuid(null, conns), "");
    }
}
