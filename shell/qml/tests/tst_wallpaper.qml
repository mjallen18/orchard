import QtQuick
import QtTest
import "../lib/wallpaper.js" as W

TestCase {
    name: "Wallpaper"

    function test_usesUrlbaseForUhd() {
        compare(W.bingImageUrl('{"images":[{"url":"/th?id=OHR.Foo_1920x1080.jpg&rf=x","urlbase":"/th?id=OHR.Foo"}]}'),
                "https://www.bing.com/th?id=OHR.Foo_UHD.jpg");
    }
    function test_fallsBackToUrl() {
        compare(W.bingImageUrl('{"images":[{"url":"/th?id=OHR.Bar_1920x1080.jpg"}]}'),
                "https://www.bing.com/th?id=OHR.Bar_1920x1080.jpg");
    }
    function test_badBodies() {
        compare(W.bingImageUrl(""), null);
        compare(W.bingImageUrl("<html>"), null);
        compare(W.bingImageUrl('{"images":[]}'), null);
    }

    function test_sourcePrefersEnv() {
        compare(W.source("/a/b.png", "/s"), "/a/b.png");
    }
    function test_sourceFallsBackToState() {
        compare(W.source("", "/s"), "/s/wallpaper.jpg");
        compare(W.source(undefined, "/s"), "/s/wallpaper.jpg");
        compare(W.source(null, "/s"), "/s/wallpaper.jpg");
    }

    function test_desktopState() {
        var s = W.parseDesktopState(W.serializeDesktopState({ brightnessOffset: -0.14012 }));
        compare(s.brightnessOffset, -0.14);
        compare(W.parseDesktopState("").brightnessOffset, 0);
        compare(W.parseDesktopState('{"brightnessOffset": 9}').brightnessOffset, 0.6);
        compare(W.parseDesktopState('{"brightnessOffset": "x"}').brightnessOffset, 0);
        compare(W.parseDesktopState("").keyboardLevel, 0.5);
        var k = W.parseDesktopState(W.serializeDesktopState({ keyboardLevel: 0.31234 }));
        compare(k.keyboardLevel, 0.312);
        compare(W.parseDesktopState('{"keyboardLevel": 0}').keyboardLevel, 0.05);
        compare(W.parseDesktopState('{"keyboardLevel": 3}').keyboardLevel, 1);
        // The choices moved to Preferences: not written here any more.
        verify(W.serializeDesktopState({ wallpaper: "/x.png" }).indexOf("wallpaper") < 0);
        compare(W.parseDesktopState(W.serializeDesktopState({})).keyboardLevel, 0.5);
    }

    function test_effectiveWallpaper() {
        compare(W.effective("", ""), { bing: true, path: "" });
        compare(W.effective("", "/nix/w.jpg"), { bing: false, path: "/nix/w.jpg" });
        compare(W.effective("bing", "/nix/w.jpg"), { bing: true, path: "" });
        compare(W.effective("/p/a.jpg", "/nix/w.jpg"), { bing: false, path: "/p/a.jpg" });
        compare(W.lockSource("bing", "/nix/w.jpg", "/s"), "/s/wallpaper.jpg");
        compare(W.lockSource("", "/nix/w.jpg", "/s"), "/nix/w.jpg");
        compare(W.lockSource("/p/a.jpg", "", "/s"), "/p/a.jpg");
    }

    function test_isImage() {
        verify(W.isImage("a.JPG"));
        verify(W.isImage("b.webp"));
        verify(!W.isImage(".hidden.jpg"));
        verify(!W.isImage("notes.txt"));
    }

    function test_meanLuminance() {
        compare(W.meanLuminance([255, 255, 255, 255]), 1);
        compare(W.meanLuminance([0, 0, 0, 255, 255, 255, 255, 255]), 0.5);
        // Transparent pixels don't count.
        compare(W.meanLuminance([0, 0, 0, 0, 255, 255, 255, 255]), 1);
        compare(W.meanLuminance([]), -1);
        compare(W.meanLuminance([9, 9, 9, 0]), -1);
        fuzzyCompare(W.meanLuminance([0, 255, 0, 255]), 0.7152, 1e-9);
    }
    function test_barTextDark() {
        verify(!W.barTextDark(-1));
        verify(!W.barTextDark(0.2));
        verify(!W.barTextDark(0.6));
        verify(W.barTextDark(0.85));
    }
    function test_edgeContrast() {
        compare(W.edgeContrast([], 4), -1);
        compare(W.edgeContrast([1, 2, 3, 255], 0), -1);
        // Flat strip: no steps.
        compare(W.edgeContrast([9, 9, 9, 255, 9, 9, 9, 255, 9, 9, 9, 255, 9, 9, 9, 255], 2), 0);
        // 2x2 checkerboard of black and white: every step is a full one.
        compare(W.edgeContrast([0, 0, 0, 255, 255, 255, 255, 255,
                                255, 255, 255, 255, 0, 0, 0, 255], 2), 1);
        // One row, black then white then white: steps 1 and 0.
        compare(W.edgeContrast([0, 0, 0, 255, 255, 255, 255, 255, 255, 255, 255, 255], 3), 0.5);
    }
    function test_barNeedsBackdrop() {
        verify(!W.barNeedsBackdrop(-1));
        verify(!W.barNeedsBackdrop(0.038));
        verify(W.barNeedsBackdrop(0.06));
    }
    function test_barStrip() {
        // A 16:9 image on the 1728x1117 panel: full height, sides cropped.
        var r = W.barStrip(3456, 1944, 1728, 1117, 37);
        var scale = 1117 / 1944;
        fuzzyCompare(r.y, 0, 1e-9);
        fuzzyCompare(r.w, 1728 / scale, 1e-9);
        fuzzyCompare(r.x, (3456 - 1728 / scale) / 2, 1e-9);
        fuzzyCompare(r.h, 37 / scale, 1e-9);
        // Exact aspect: the whole width, bar share of the height.
        r = W.barStrip(200, 100, 100, 50, 5);
        compare([r.x, r.y, r.w, r.h], [0, 0, 200, 10]);
        // Taller image: top and bottom cropped.
        r = W.barStrip(100, 200, 100, 100, 10);
        compare([r.x, r.y, r.w, r.h], [0, 50, 100, 10]);
    }
    function test_bottomStrip() {
        // Exact aspect: the whole width, last rows.
        var r = W.bottomStrip(200, 100, 100, 50, 5);
        compare([r.x, r.y, r.w, r.h], [0, 90, 200, 10]);
        // Taller image: top and bottom cropped, strip ends where the view ends.
        r = W.bottomStrip(100, 200, 100, 100, 10);
        compare([r.x, r.y, r.w, r.h], [0, 140, 100, 10]);
    }
    function test_desktopMenuModel() {
        var m = W.desktopMenuModel();
        compare(m[0].label, "Change Wallpaper…"); compare(m[0].action, "wallpaper");
        verify(m[1].separator);
        compare(m[2].action, "desktop-folder");
    }
    function test_menuOrigin() {
        // Room on both sides: at the pointer.
        compare(W.menuOrigin(100, 200, 220, 90, 1728, 1117), {x: 100, y: 200});
        // Near the right edge: to the left of the pointer.
        compare(W.menuOrigin(1700, 200, 220, 90, 1728, 1117), {x: 1480, y: 200});
        // Near the bottom: above the pointer.
        compare(W.menuOrigin(100, 1100, 220, 90, 1728, 1117), {x: 100, y: 1010});
        // Never past the top-left corner, and whole pixels.
        compare(W.menuOrigin(10.6, 20.2, 220, 90, 100, 50), {x: 0, y: 0});
    }
}
