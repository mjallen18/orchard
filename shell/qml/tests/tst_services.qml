import QtQuick
import QtTest
import "../lib/services.js" as S

TestCase {
    name: "services"

    function test_brightnessSample() {
        var b = S.parseBrightness("apple-panel-bl,backlight,250,49%,500\n");
        verify(b !== null);
        compare(b.value, 0.5);
        compare(b.max, 500);
        compare(b.name, "apple-panel-bl");
    }

    // The name brightnessctl resolved a glob to (KeyboardBacklight's sysfs paths).
    function test_brightnessName() {
        compare(S.parseBrightness("tpacpi::kbd_backlight,leds,1,50%,2").name, "tpacpi::kbd_backlight");
    }

    function test_brightnessFull() {
        compare(S.parseBrightness("kbd_backlight,leds,255,100%,255").value, 1);
    }

    // On the keys' -e4 curve, half the raw level is brightnessctl's 84%.
    function test_brightnessExponent() {
        var b = S.parseBrightness("apple-panel-bl,backlight,250,84%,500", 4);
        compare(Math.round(b.value * 100), 84);
        compare(S.parseBrightness("a,backlight,250,50%,500", 1).value, 0.5);
        compare(S.parseBrightness("a,backlight,500,100%,500", 4).value, 1);
        compare(S.parseBrightness("a,backlight,0,0%,500", 4).value, 0);
    }

    function test_brightnessEmptyOrMissing() {
        compare(S.parseBrightness(""), null);
        compare(S.parseBrightness(undefined), null);
        compare(S.parseBrightness("Device 'x' not found.\n"), null);
    }

    function test_brightnessBadNumbers() {
        compare(S.parseBrightness("a,backlight,x,0%,0"), null);
        compare(S.parseBrightness("a,backlight,5,1%,0"), null);
    }

    function test_percent() {
        compare(S.brightnessPercent(0.5, 0), 50);
        compare(S.brightnessPercent(0, 1), 1);
        compare(S.brightnessPercent(2, 0), 100);
        compare(S.brightnessPercent(-1, 0), 0);
    }

    function test_pickPlayer() {
        compare(S.pickPlayer([]), -1);
        compare(S.pickPlayer([false, false]), 1);
        compare(S.pickPlayer([false, true, true]), 1);
        compare(S.pickPlayer([true, false]), 0);
    }

    function test_brightnessSelector() {
        compare(S.brightnessSelector("kbd_backlight"), ["-d", "kbd_backlight"]);
        // Empty: the first device of the backlight class (any laptop panel).
        compare(S.brightnessSelector(""), ["-c", "backlight"]);
    }
}
