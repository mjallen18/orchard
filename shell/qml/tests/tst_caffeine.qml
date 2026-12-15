import QtQuick
import QtTest
import "../lib/caffeine.js" as C

TestCase {
    name: "caffeine"

    function test_triggerApp() {
        var w = [{ appId: "firefox" }, { appId: "mpv" }];
        compare(C.triggerApp(w, ["MPV"]), "mpv");
        compare(C.triggerApp(w, ["steam"]), "");
        compare(C.triggerApp(w, []), "");
        compare(C.triggerApp([], ["mpv"]), "");
        compare(C.triggerApp([{}], ["mpv"]), "");
    }

    function test_subtitle() {
        compare(C.subtitle(false, "mpv"), "mpv");
        compare(C.subtitle(true, "mpv"), "");
        compare(C.subtitle(false, ""), "");
    }
}
