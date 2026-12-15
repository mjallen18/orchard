import QtQuick
import QtTest
import "../lib/format.js" as F

TestCase {
    name: "format"

    function test_clockString() {
        compare(F.clockString(new Date(2026, 11, 7, 14, 5)), "Mon Dec 7  2:05 PM");
        compare(F.clockString(new Date(2026, 0, 1, 0, 0)), "Thu Jan 1  12:00 AM");
    }

    function test_clockOptions() {
        var d = new Date(2026, 11, 7, 14, 5, 9);
        compare(F.clockString(d, {}), "Mon Dec 7  2:05 PM");
        compare(F.clockString(d, { hour24: true }), "Mon Dec 7  14:05");
        compare(F.clockString(new Date(2026, 11, 7, 9, 5), { hour24: true }), "Mon Dec 7  09:05");
        compare(F.clockString(d, { seconds: true }), "Mon Dec 7  2:05:09 PM");
        compare(F.clockString(d, { hour24: true, seconds: true }), "Mon Dec 7  14:05:09");
        compare(F.clockString(d, { weekday: false }), "Dec 7  2:05 PM");
        compare(F.clockString(d, { date: false }), "Mon  2:05 PM");
        compare(F.clockString(d, { weekday: false, date: false }), "2:05 PM");
        compare(F.clockString(d, { weekday: false, date: false, hour24: true }), "14:05");
    }
}
