import QtQuick
import QtTest
import "../lib/layout.js" as L

TestCase {
    name: "layout"

    function test_notchFor() {
        compare(L.notchFor("panel-1", "", 761, 967), null);
        compare(L.notchFor("panel-2", "panel-1", 761, 967), null);
        compare(L.notchFor("panel-1", "panel-1", 761, 967), { left: 761, right: 967 });
    }

    function test_allFit() {
        compare(L.fitBeforeNotch(10, [40, 50, 60], 20, 400), { visible: 3, elideFirstTo: null });
    }

    function test_hidesItemsThatWouldReachNotch() {
        compare(L.fitBeforeNotch(10, [40, 50, 60, 70], 20, 230), { visible: 3, elideFirstTo: null });
    }

    function test_elidesSingleLongTitle() {
        compare(L.fitBeforeNotch(10, [500, 50], 20, 230), { visible: 1, elideFirstTo: 220 });
    }
}
