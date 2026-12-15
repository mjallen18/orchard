import QtQuick
import QtTest
import "../lib/hotcorners.js" as H

TestCase {
    name: "hotcorners"

    function test_actions() {
        compare(H.values()[0], "none");
        compare(H.argv("none"), []);
        compare(H.argv("bogus"), []);
        compare(H.argv("lock"), ["loginctl", "lock-session"]);
        compare(H.argv("missioncontrol").slice(2), ["call", "missioncontrol", "toggle"]);
        // A caller changing the result must not change the table.
        H.argv("lock").push("x");
        compare(H.argv("lock").length, 2);
        compare(H.action("spotlight").label, "Spotlight");
    }

    function test_corners() {
        compare(H.CORNERS.length, 4);
        compare(H.corner("bottomRight").key, "hotcorners.bottomRight");
        compare(H.corner("middle"), null);
        verify(H.DWELL_MS > 0);
        verify(H.COOLDOWN_MS > H.DWELL_MS);
        compare(H.argv("screenshot")[4], "open");
    }
}
