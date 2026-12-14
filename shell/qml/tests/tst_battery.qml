import QtQuick
import QtTest
import "../lib/battery.js" as B

TestCase {
    name: "battery"

    // Feed percentages in order; return the levels warned about.
    function run(steps) {
        var warned = 101;
        var shown = [];
        steps.forEach(s => {
            var r = B.lowBattery(s[0], s[1], warned);
            warned = r.warned;
            if (r.level)
                shown.push(r.level);
        });
        return shown;
    }

    function test_dischargeWarnsEachLevelOnce() {
        compare(run([[50, true], [11, true], [10, true], [9, true], [6, true], [5, true], [4, true], [1, true]]), [10, 5]);
    }

    function test_startsLow() {
        // The shell starting at 4% shows only the 5% warning.
        compare(run([[4, true], [3, true]]), [5]);
    }

    function test_chargingRearms() {
        compare(run([[10, true], [11, false], [12, false], [10, true]]), [10, 10]);
        // Plugged in below the threshold: nothing.
        compare(run([[8, false], [7, false]]), []);
    }

    function test_noBattery() {
        compare(run([[-1, true], [-1, false]]), []);
    }

    function test_warning() {
        compare(B.warning(10).urgency, "normal");
        verify(B.warning(10).body.indexOf("10%") === 0);
        compare(B.warning(5).urgency, "critical");
    }
}
