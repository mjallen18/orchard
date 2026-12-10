import QtQuick
import QtTest
import "../lib/missioncontrol.js" as MC

TestCase {
    name: "MissionControl"

    function overlaps(a, b) {
        return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
    }

    function inside(r, area) {
        return r.x >= area.x - 1 && r.y >= area.y - 1 && r.x + r.w <= area.x + area.w + 1 && r.y + r.h <= area.y + area.h + 1;
    }

    function test_labelsAndSpaces() {
        compare(MC.desktopLabel(0), "Desktop 1");
        compare(MC.desktopLabel(2), "Desktop 3");
        compare(MC.spaces([{ id: 3, monitor: "eDP-1" }, { id: 1, monitor: "eDP-1" }, { id: -98, monitor: "eDP-1" }, { id: 2, monitor: "HDMI-A-1" }], "eDP-1"), [1, 3]);
        compare(MC.spaces([{ id: 2, monitor: "a" }, { id: 1, monitor: "b" }], ""), [1, 2]);
        compare(MC.newSpaceId([1, 3, -99]), 4);
        compare(MC.newSpaceId([]), 1);
    }

    function test_layoutEmpty() {
        compare(MC.layout([], { x: 0, y: 0, w: 100, h: 100 }, 10, 1), []);
    }

    function test_layoutSingleNotEnlarged() {
        var r = MC.layout([{ key: "a", x: 0, y: 0, w: 400, h: 300 }], { x: 0, y: 0, w: 1600, h: 900 }, 40, 0.8);
        compare(r.length, 1);
        compare(r[0].w, 320);
        compare(r[0].h, 240);
        // Centred.
        compare(r[0].x, 640);
        compare(r[0].y, 330);
    }

    function test_layoutNoOverlapAndInside() {
        var area = { x: 50, y: 200, w: 1600, h: 800 };
        var wins = [];
        for (var i = 0; i < 7; i++)
            wins.push({ key: "w" + i, x: 30 * i, y: 20 * i, w: 1000 + 40 * i, h: 700 });
        var r = MC.layout(wins, area, 30, 0.8);
        compare(r.length, 7);
        for (var a = 0; a < r.length; a++) {
            verify(inside(r[a], area), "inside " + JSON.stringify(r[a]));
            for (var b = a + 1; b < r.length; b++)
                verify(!overlaps(r[a], r[b]), "no overlap " + a + "/" + b);
        }
    }

    function test_layoutKeepsSpatialOrder() {
        // Side by side windows stay left/right of each other.
        var r = MC.layout([{ key: "right", x: 900, y: 50, w: 800, h: 600 }, { key: "left", x: 0, y: 60, w: 800, h: 600 }], { x: 0, y: 0, w: 1600, h: 900 }, 40, 1);
        verify(r[1].x < r[0].x, "left window stays on the left");
        compare(r[0].key, "right");
    }

    function test_layoutSkipsEmptyWindows() {
        var r = MC.layout([{ key: "a", x: 0, y: 0, w: 0, h: 10 }, { key: "b", x: 0, y: 0, w: 10, h: 10 }], { x: 0, y: 0, w: 100, h: 100 }, 0, 1);
        compare(r.length, 1);
        compare(r[0].key, "b");
    }

    function test_miniRect() {
        compare(MC.miniRect({ x: 864, y: 0, w: 864, h: 558 }, { x: 0, y: 0, w: 1728, h: 1117 }, { w: 172, h: 111 }), { x: 86, y: 0, w: 86, h: 55 });
        compare(MC.miniRect({ x: 1728, y: 10, w: 1, h: 1 }, { x: 1728, y: 0, w: 1728, h: 1117 }, { w: 172, h: 111 }).x, 0);
    }

    function test_switchLua() {
        compare(MC.switchLua(3), 'hl.dispatch(hl.dsp.focus({ workspace = "3" }))');
        compare(MC.switchLua(-98), "");
        compare(MC.switchLua("1; os.execute"), "");
    }
}
