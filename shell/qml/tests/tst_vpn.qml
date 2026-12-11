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
}
