import QtQuick
import QtTest
import "../lib/autobrightness.js" as AB

TestCase {
    name: "autobrightness"

    function test_curve() {
        fuzzyCompare(AB.curve(0), 0.04, 0.001);
        fuzzyCompare(AB.curve(9), 0.26, 0.001);
        fuzzyCompare(AB.curve(99), 0.48, 0.001);
        compare(AB.curve(100000), 1);
        compare(AB.curve(-5), AB.curve(0));
        verify(AB.curve(10) < AB.curve(100));
    }

    function test_offsetAndTarget() {
        // At 12% in a 9-lux room the user is 0.14 below the curve.
        fuzzyCompare(AB.learn(0.12, 9), -0.14, 0.001);
        fuzzyCompare(AB.target(9, AB.learn(0.12, 9)), 0.12, 0.001);
        // The offset carries to other light levels.
        fuzzyCompare(AB.target(99, -0.14), 0.34, 0.001);
        compare(AB.target(0, -0.5), AB.MIN);
        compare(AB.learn(1, 0), AB.OFFSET_LIMIT);
    }

    function test_smoothing() {
        fuzzyCompare(AB.smooth(-1, 99), 2, 0.0001);
        fuzzyCompare(AB.smooth(2, 9999, 0.25), 2.5, 0.0001);
        fuzzyCompare(AB.fromLog(2), 99, 0.0001);
    }

    function test_hysteresisAndRamp() {
        verify(!AB.needsChange(0.30, 0.32));
        verify(AB.needsChange(0.30, 0.40));
        verify(AB.needsChange(0.02, 0.05));
        compare(AB.step(0.30, 0.40, 0.01), 0.31);
        compare(AB.step(0.30, 0.20, 0.01), 0.29);
        compare(AB.step(0.30, 0.305, 0.01), 0.305);
        verify(!AB.changedByUser(0.31, 0.30));
        verify(AB.changedByUser(0.40, 0.30));
        verify(!AB.changedByUser(0.40, -1));
    }

    function test_parseMonitorLine() {
        compare(AB.parseMonitorLine("=== Has ambient light sensor (value: 3.500000, unit: lux)"), { sensor: true, lux: 3.5 });
        compare(AB.parseMonitorLine("    Light changed: 7.897698 (lux)").lux, 7.897698);
        compare(AB.parseMonitorLine("=== No ambient light sensor"), { sensor: false });
        compare(AB.parseMonitorLine("    Waiting for iio-sensor-proxy to appear"), null);
        compare(AB.parseMonitorLine("    Light changed: 50.0 (vendor)").lux, 99);
        compare(AB.parseMonitorLine("    Light changed: -3 (lux)").lux, 0);
    }

    function test_parseInfo() {
        compare(AB.parseInfo("apple-panel-bl,backlight,59,12%,500\n"), { device: "apple-panel-bl", max: 500 });
        compare(AB.parseInfo(""), null);
        compare(AB.parseInfo("x,backlight,1,1%,0"), null);
    }

    function test_keyboard() {
        verify(AB.kbdLit(null, 3, 15, 60));
        verify(!AB.kbdLit(null, 200, 15, 60));
        verify(AB.kbdLit(null, 30, 15, 60));
        verify(!AB.kbdLit(null, 45, 15, 60));
        // Between the thresholds the previous state holds.
        verify(AB.kbdLit(true, 45, 15, 60));
        verify(!AB.kbdLit(false, 20, 15, 60));
        verify(!AB.kbdLit(true, 60, 15, 60));
        verify(AB.kbdLit(false, 15, 15, 60));
        compare(AB.kbdTarget(false, 0.7), 0);
        compare(AB.kbdTarget(true, 0.7), 0.7);
        compare(AB.kbdTarget(true, 0.01), 0.05);
        compare(AB.kbdTarget(true, 0), 0.5);
        compare(AB.kbdLearn(0.4), 0.4);
        compare(AB.kbdLearn(0.03), 0.05);
        compare(AB.kbdLearn(0), null);
    }
}
