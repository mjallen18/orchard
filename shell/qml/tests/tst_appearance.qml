import QtQuick
import QtTest
import "../lib/appearance.js" as A
import "../lib/prefs.js" as P

TestCase {
    name: "Appearance"

    function test_fixedModes() {
        verify(A.isDark("dark", "07:00", "19:00", 12 * 60));
        verify(!A.isDark("light", "07:00", "19:00", 0));
        // Unknown modes are dark, the default.
        verify(A.isDark("sepia", "07:00", "19:00", 12 * 60));
    }

    function test_autoDaytime() {
        verify(A.isDark("auto", "07:00", "19:00", 6 * 60 + 59));
        verify(!A.isDark("auto", "07:00", "19:00", 7 * 60));
        verify(!A.isDark("auto", "07:00", "19:00", 18 * 60 + 59));
        verify(A.isDark("auto", "07:00", "19:00", 19 * 60));
        verify(A.isDark("auto", "07:00", "19:00", 0));
    }

    function test_autoAcrossMidnight() {
        // A night-shift worker: light from 20:00 to 04:00.
        verify(!A.isDark("auto", "20:00", "04:00", 23 * 60));
        verify(!A.isDark("auto", "20:00", "04:00", 2 * 60));
        verify(A.isDark("auto", "20:00", "04:00", 12 * 60));
    }

    function test_autoBrokenTimes() {
        verify(A.isDark("auto", "07:00", "07:00", 12 * 60));
        verify(A.isDark("auto", "7am", "19:00", 12 * 60));
    }

    function test_accent() {
        compare(A.accent("blue", true), "#0a84ff");
        compare(A.accent("blue", false), "#007aff");
        compare(A.accent("nope", true), "#0a84ff");
        // Every accent the settings offer has both colours.
        compare(P.SCHEMA["appearance.accent"].values, A.ACCENT_NAMES);
        A.ACCENT_NAMES.forEach(function (n) {
            compare(A.ACCENTS[n].length, 2, n);
        });
    }

    function test_msToNextMinute() {
        compare(A.msToNextMinute(new Date(2026, 0, 1, 12, 0, 59, 500)), 500);
        compare(A.msToNextMinute(new Date(2026, 0, 1, 12, 0, 0, 0)), 60000);
    }

    function test_inWindow() {
        verify(A.inWindow("09:00", "17:00", 12 * 60));
        verify(!A.inWindow("09:00", "17:00", 17 * 60));
        // Across midnight.
        verify(A.inWindow("22:00", "07:00", 23 * 60));
        verify(A.inWindow("22:00", "07:00", 6 * 60 + 59));
        verify(!A.inWindow("22:00", "07:00", 7 * 60));
        // Empty or bad windows are never in.
        verify(!A.inWindow("08:00", "08:00", 8 * 60));
        verify(!A.inWindow("x", "07:00", 60));
    }
}
