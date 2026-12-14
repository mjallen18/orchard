import QtQuick
import QtTest
import "../lib/calendar.js" as Cal

TestCase {
    name: "calendar"

    function days(weeks) {
        return weeks.map(w => w.map(c => c.day));
    }

    function test_mondayStart() {
        // December 2026 starts on a Tuesday and has 31 days.
        var weeks = Cal.monthGrid(2026, 11, 1, null);
        compare(weeks.length, 5);
        compare(days(weeks)[0], [0, 1, 2, 3, 4, 5, 6]);
        compare(days(weeks)[4], [28, 29, 30, 31, 0, 0, 0]);
    }

    function test_sundayStart() {
        var weeks = Cal.monthGrid(2026, 11, 0, null);
        compare(days(weeks)[0], [0, 0, 1, 2, 3, 4, 5]);
        // 7 is Sunday too.
        compare(days(Cal.monthGrid(2026, 11, 7, null)), days(weeks));
    }

    function test_sixWeeks() {
        // August 2026 starts on a Saturday: six rows from Sunday.
        compare(Cal.monthGrid(2026, 7, 0, null).length, 6);
        // February 2026 from Sunday: exactly four rows.
        compare(Cal.monthGrid(2026, 1, 0, null).length, 4);
    }

    function test_today() {
        var weeks = Cal.monthGrid(2026, 11, 1, new Date(2026, 11, 14, 9, 30));
        var marked = [];
        weeks.forEach(w => w.forEach(c => { if (c.today) marked.push(c.day); }));
        compare(marked, [14]);
        // Another month: nothing marked.
        var other = Cal.monthGrid(2026, 10, 1, new Date(2026, 11, 14));
        verify(other.every(w => w.every(c => !c.today)));
    }

    function test_weekdays() {
        var names = ["S", "M", "T", "W", "T", "F", "S"];
        compare(Cal.weekdays(1, d => names[d]), ["M", "T", "W", "T", "F", "S", "S"]);
        compare(Cal.weekdays(0, d => names[d]), names);
    }
}
