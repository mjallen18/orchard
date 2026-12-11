import QtQuick
import QtTest
import "../lib/vpn.js" as V

TestCase {
    name: "vpn"

    function test_names() {
        compare(V.unit("jallen-nebula"), "nebula@jallen-nebula.service");
        compare(V.unit("a b"), "");
        compare(V.unit("x;rm"), "");
        compare(V.unit(".."), "");
        compare(V.toggleArgs("home", true), ["systemctl", "start", "nebula@home.service"]);
        compare(V.toggleArgs("home", false), ["systemctl", "stop", "nebula@home.service"]);
        compare(V.toggleArgs("bad name", true), []);
        compare(V.addrArgs("nebula0"), ["ip", "-j", "-4", "addr", "show", "dev", "nebula0"]);
        compare(V.addrArgs("-x y"), []);
        compare(V.statusArgs("n")[2], "nebula@n.service");
    }

    function test_parseShow() {
        compare(V.parseShow("ActiveState=active\nSubState=running\nActiveEnterTimestamp=Thu 2026-12-10 16:15:06 CST\n"),
                { state: "connected", since: "Thu 2026-12-10 16:15:06 CST" });
        compare(V.parseShow("ActiveState=inactive\nSubState=dead\nActiveEnterTimestamp=\n"), { state: "disconnected", since: "" });
        compare(V.parseShow("ActiveState=activating\n").state, "connecting");
        compare(V.parseShow("ActiveState=deactivating\n").state, "disconnecting");
        compare(V.parseShow("ActiveState=failed\n").state, "failed");
        compare(V.parseShow("").state, "disconnected");
    }

    function test_parseAddr() {
        compare(V.parseAddr('[{"ifname":"nebula0","addr_info":[{"family":"inet","local":"10.1.1.8","prefixlen":24}]}]'), "10.1.1.8/24");
        compare(V.parseAddr("[]"), "");
        compare(V.parseAddr("nope"), "");
    }

    function test_labels() {
        compare(V.since("Thu 2026-12-10 16:15:06 CST", "2026-12-10"), "16:15");
        compare(V.since("Thu 2026-12-10 16:15:06 CST", "2026-12-11"), "2026-12-10 16:15");
        compare(V.since("", "2026-12-10"), "—");
        compare(V.statusLabel("connected", "10.1.1.8/24"), "Connected · 10.1.1.8");
        compare(V.statusLabel("connected", ""), "Connected");
        compare(V.statusLabel("connecting", ""), "Connecting…");
        compare(V.statusLabel("failed", ""), "Couldn't connect");
        compare(V.statusLabel("disconnected", ""), "Not Connected");
    }

    function test_showAll() {
        compare(V.statusArgsAll(["a", "bad name", "b"]),
                ["systemctl", "show", "nebula@a.service", "nebula@b.service",
                 "-p", "Id", "-p", "ActiveState", "-p", "SubState", "-p", "ActiveEnterTimestamp"]);
        compare(V.statusArgsAll([]), []);
        var all = V.parseShowAll("Id=nebula@a.service\nActiveState=active\nSubState=running\nActiveEnterTimestamp=Thu 2026-12-10 16:15:06 CST\n\n"
                                 + "Id=nebula@b.service\nActiveState=inactive\nSubState=dead\nActiveEnterTimestamp=\n\n"
                                 + "Id=sshd.service\nActiveState=active\n");
        compare(all.a, { state: "connected", since: "Thu 2026-12-10 16:15:06 CST" });
        compare(all.b.state, "disconnected");
        compare(Object.keys(all).length, 2);
        compare(V.parseShowAll(""), {});
    }

    function test_addrFor() {
        var j = '[{"ifname":"lo","addr_info":[{"family":"inet","local":"127.0.0.1","prefixlen":8}]},'
              + '{"ifname":"nebula0","addr_info":[{"family":"inet","local":"10.1.1.8","prefixlen":24}]}]';
        compare(V.addrFor(j, "nebula0"), "10.1.1.8/24");
        compare(V.addrFor(j, "nebula1"), "");
        compare(V.addrFor(j, ""), "");
        compare(V.addrFor("nope", "nebula0"), "");
        compare(V.addrAllArgs(), ["ip", "-j", "-4", "addr", "show"]);
    }

    function test_views() {
        compare(V.shownState("disconnected", "start"), "connecting");
        compare(V.shownState("connected", "stop"), "disconnecting");
        compare(V.shownState("connected", ""), "connected");
        compare(V.shownState(undefined, ""), "disconnected");
        verify(V.isOn("connected"));
        verify(V.isOn("connecting"));
        verify(!V.isOn("failed"));
        compare(V.connected(["a", "b", "c"], { a: { state: "connected" }, b: { state: "failed" }, c: { state: "connected" } }), ["a", "c"]);
        compare(V.connected(["a"], {}), []);
        compare(V.tileSubtitle("connected"), "Connected");
        compare(V.tileSubtitle("disconnected"), "Not Connected");
        compare(V.tileSubtitle("failed"), "Couldn't connect");
    }

    function test_linkEvent() {
        verify(V.linkEvent("7: nebula0: <POINTOPOINT,MULTICAST,NOARP,UP,LOWER_UP> mtu 1300 qdisc fq_codel", ["nebula0"]));
        verify(V.linkEvent("Deleted 7: nebula0: <POINTOPOINT,MULTICAST,NOARP> mtu 1300", ["nebula0"]));
        verify(!V.linkEvent("3: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500", ["nebula0"]));
        verify(!V.linkEvent("7: nebula01: <UP> mtu 1300", ["nebula0"]));
        verify(V.linkEvent("3: wlan0: <UP> mtu 1500", ["nebula0", ""]));
        verify(!V.linkEvent("7: nebula0: <UP>", []));
    }
}
