import QtQuick
import QtTest
import "../lib/osd.js" as O

TestCase {
    name: "osd"

    function test_kinds() {
        verify(O.isKind("volume"));
        verify(O.isKind("display"));
        verify(O.isKind("keyboard"));
        verify(!O.isKind(""));
        verify(!O.isKind("brightness"));
        compare(O.card("nope", 0.5, false, 0.5, 0.5), null);
    }

    function test_volume() {
        var c = O.card("volume", 0.5, false, 0, 0);
        compare(c.title, "Sound");
        compare(c.icon, "speaker-2");
        compare(c.iconMax, "speaker-3");
        compare(c.value, 0.5);
    }

    function test_mutedShowsEmptyTrack() {
        var c = O.card("volume", 0.8, true, 0, 0);
        compare(c.icon, "speaker-muted");
        compare(c.value, 0);
    }

    function test_brightness() {
        var d = O.card("display", 0, false, 0.17, 0.9);
        compare(d.title, "Display");
        compare(d.icon, "sun");
        compare(d.value, 0.17);
        var k = O.card("keyboard", 0, false, 0.17, 0.9);
        compare(k.title, "Keyboard Brightness");
        compare(k.value, 0.9);
    }

    function test_clampsOutOfRange() {
        // wpctl allows boosting past 100%; the track stops at full.
        compare(O.card("volume", 1.5, false, 0, 0).value, 1);
        compare(O.card("display", 0, false, -1, 0).value, 0);
        compare(O.card("display", 0, false, undefined, 0).value, 0);
    }
}
