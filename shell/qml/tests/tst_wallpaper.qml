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
        compare(W.parseDesktopState("").wallpaper, "");
        compare(W.parseDesktopState('{"wallpaper": "bing"}').wallpaper, "bing");
        compare(W.parseDesktopState('{"wallpaper": "/p/a.jpg"}').wallpaper, "/p/a.jpg");
        compare(W.parseDesktopState('{"wallpaper": "rel.jpg"}').wallpaper, "");
        compare(W.parseDesktopState(W.serializeDesktopState({ wallpaper: "/x.png" })).wallpaper, "/x.png");
        compare(W.parseDesktopState("").autoBrightness, false);
        var s = W.parseDesktopState(W.serializeDesktopState({ wallpaper: "", autoBrightness: true, brightnessOffset: -0.14012 }));
        compare(s.autoBrightness, true);
        compare(s.brightnessOffset, -0.14);
        compare(W.parseDesktopState('{"brightnessOffset": 9}').brightnessOffset, 0.6);
        compare(W.parseDesktopState('{"brightnessOffset": "x"}').brightnessOffset, 0);
        compare(W.parseDesktopState("").autoKeyboard, false);
        compare(W.parseDesktopState("").keyboardLevel, 0.5);
        var k = W.parseDesktopState(W.serializeDesktopState({ autoKeyboard: true, keyboardLevel: 0.31234 }));
        compare(k.autoKeyboard, true);
        compare(k.keyboardLevel, 0.312);
        compare(W.parseDesktopState('{"keyboardLevel": 0}').keyboardLevel, 0.05);
        compare(W.parseDesktopState('{"keyboardLevel": 3}').keyboardLevel, 1);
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
}
