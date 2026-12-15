import QtQuick
import QtTest
import "../lib/printers.js" as P

TestCase {
    name: "printers"

    function test_names() {
        verify(P.validName("Brother_HL-L2370DW_series"));
        verify(!P.validName("a b"));
        verify(!P.validName("a/b"));
        verify(!P.validName("a#b"));
        verify(!P.validName(""));
        verify(P.validJob("Brother-12"));
        verify(!P.validJob("12"));
        verify(!P.validJob("x; rm -r"));
        verify(P.validUri("dnssd://Brother%20HL._ipp._tcp.local/?uuid=1"));
        verify(P.validUri("usb://Brother/HL?serial=1"));
        verify(!P.validUri("file:///etc/passwd"));
        verify(!P.validUri("socket://10.0.0.5"));
        verify(!P.validUri("ipp://a b"));
    }

    function test_args() {
        compare(P.defaultArgs("Lab"), ["lpoptions", "-d", "Lab"]);
        compare(P.defaultArgs("bad name"), []);
        compare(P.cancelArgs("Lab-3"), ["cancel", "Lab-3"]);
        compare(P.cancelArgs("-a"), []);
        compare(P.enableArgs("Lab", false), ["cupsdisable", "Lab"]);
        compare(P.enableArgs("Lab", true), ["cupsenable", "Lab"]);
        compare(P.removeArgs("Lab"), ["lpadmin", "-x", "Lab"]);
        compare(P.removeArgs("a;b"), []);
        compare(P.addArgs("Lab", "ipp://10.0.0.5/ipp/print"),
                ["lpadmin", "-p", "Lab", "-E", "-v", "ipp://10.0.0.5/ipp/print", "-m", "everywhere"]);
        compare(P.addArgs("Lab", "file:///x"), []);
        compare(P.addArgs("bad name", "ipp://h/p"), []);
        compare(P.testPageArgs("Lab").slice(0, 2), ["sh", "-c"]);
        compare(P.testPageArgs("Lab")[5], "Lab");
        compare(P.testPageArgs("x y"), []);
    }

    function test_parseStatus() {
        var s = P.parseStatus(
            "printer A is idle.  enabled since Tue 15 Dec 2026 04:04:45 AM CST\n"
            + "printer B now printing B-4.  enabled since Tue 15 Dec 2026 04:04:45 AM CST\n"
            + "printer C disabled since Tue 15 Dec 2026 04:04:45 AM CST -\n"
            + "\tPaused\n"
            + "system default destination: B\n"
            + "device for A: implicitclass://A/\n"
            + "device for B: usb://Brother/HL?serial=1\n"
            + "device for C: ipp://c/\n");
        compare(s.default, "B");
        compare(s.printers.length, 3);
        compare(s.printers[0], { name: "A", state: "idle", reason: "", device: "implicitclass://A/" });
        compare(s.printers[1].state, "printing");
        compare(s.printers[2].state, "paused");
        compare(s.printers[2].reason, "Paused");
        compare(s.printers[2].device, "ipp://c/");
        compare(P.parseStatus("no system default destination\n").default, "");
        compare(P.parseStatus("").printers, []);
    }

    function test_parseJobs() {
        var j = P.parseJobs("Lab-12  matt  2048  Tue 15 Dec 2026 04:04:45 AM CST\nMy_Lab-3 bob 10 x\n");
        compare(j.length, 2);
        compare(j[0], { id: "Lab-12", printer: "Lab", user: "matt", size: 2048 });
        compare(j[1].printer, "My_Lab");
        compare(P.parseJobs(""), []);
    }

    function test_labels() {
        compare(P.connection("usb://a/b"), "USB");
        compare(P.connection("implicitclass://x/"), "Network");
        compare(P.connection("dnssd://x"), "Network");
        compare(P.connection(""), "—");
        compare(P.stateLabel({ state: "idle", reason: "" }, false), "Idle");
        compare(P.stateLabel({ state: "idle", reason: "" }, true), "Idle · Default");
        compare(P.stateLabel({ state: "printing", reason: "" }, false), "Printing…");
        compare(P.stateLabel({ state: "paused", reason: "Paused" }, false), "Paused · Paused");
        compare(P.stateLabel({ state: "paused", reason: "" }, false), "Paused");
    }

    function test_scan() {
        var text = "network ipps\nnetwork ipp\n"
            + "network dnssd://Brother%20HL-L2370DW%20series._ipp._tcp.local/?uuid=e32\n"
            + "direct usb://HP/LaserJet%20Pro?serial=1\n"
            + "direct usb://HP/LaserJet%20Pro?serial=1\n"
            + "network socket://10.0.0.9\n";
        var d = P.parseScan(text, []);
        compare(d.length, 2);
        compare(d[0].title, "Brother HL-L2370DW series");
        compare(d[0].name, "Brother_HL-L2370DW_series");
        compare(d[0].kind, "Network");
        compare(d[1].title, "HP LaserJet Pro");
        compare(d[1].kind, "USB");
        // Already a queue (case aside): left out.
        compare(P.parseScan(text, ["brother_hl-l2370dw_series"]).length, 1);
        compare(P.suggestName("  a  b!c "), "a_b_c");
    }

    function test_failure() {
        compare(P.failure("lpadmin: Forbidden"), "This needs a CUPS administrator: put your user in the wheel or lpadmin group.");
        compare(P.failure("cupsdisable: Not authorized\n"), "This needs a CUPS administrator: put your user in the wheel or lpadmin group.");
        compare(P.failure("lpadmin: Bad device-uri\nmore"), "lpadmin: Bad device-uri");
        compare(P.failure(""), "The command failed.");
    }
}
