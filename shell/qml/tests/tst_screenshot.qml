import QtQuick
import QtTest
import "../lib/screenshot.js" as S

TestCase {
    name: "screenshot"

    function test_modes() {
        compare(S.MODES.length, 5);
        compare(S.mode("window").cmd, "window");
        compare(S.mode("selection").cmd, "area");
        compare(S.mode("record-screen").cmd, "record-full");
        compare(S.mode("record-selection").cmd, "record-area");
        compare(S.mode("nope").id, "screen");
        verify(S.isRecording("record-screen"));
        verify(!S.isRecording("window"));
        compare(S.actionLabel("screen"), "Capture");
        compare(S.actionLabel("record-selection"), "Record");
        verify(S.pointerApplies("window"));
        verify(!S.pointerApplies("record-screen"));
    }

    function test_argv() {
        compare(S.argv("selection", { delay: 5, to: "desktop", pointer: true }).slice(3),
                ["sh", "area", "--delay", "5", "--to", "desktop", "--pointer"]);
        compare(S.argv("screen", {}).slice(3),
                ["sh", "full", "--delay", "0", "--to", "pictures", "--no-pointer"]);
        // Bad options fall back.
        compare(S.argv("screen", { delay: -3, to: "../etc", pointer: "yes" }).slice(5),
                ["--delay", "0", "--to", "pictures", "--no-pointer"]);
        compare(S.argv("screen", { delay: 99 }).slice(5, 6), ["--delay"]);
        compare(S.argv("screen", { delay: 99 })[6], "0");
        compare(S.argv("record-screen", { delay: 10.7 })[6], "10");
        compare(S.argv("screen", null)[0], "sh");
        verify(S.argv("window", {})[2].indexOf("exec orchard-screenshot \"$@\"") >= 0);
        compare(S.stopArgv(), ["orchard-screenshot", "record-stop"]);
    }

    function test_options() {
        compare(S.DELAYS.map(d => d.value), [0, 5, 10]);
        compare(S.LOCATIONS.map(l => l.value), ["pictures", "desktop", "documents", "clipboard"]);
        verify(S.validLocation("clipboard"));
        verify(!S.validLocation("tmp"));
    }
}
