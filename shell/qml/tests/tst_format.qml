import QtQuick
import QtTest
import "../lib/format.js" as F

TestCase {
    name: "format"

    function test_clockString() {
        compare(F.clockString(new Date(2026, 11, 7, 14, 5)), "Mon Dec 7  2:05 PM");
        compare(F.clockString(new Date(2026, 0, 1, 0, 0)), "Thu Jan 1  12:00 AM");
    }
}
