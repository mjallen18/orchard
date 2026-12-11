import QtQuick
import QtTest
import "../lib/appmenu.js" as A

TestCase {
    name: "appmenu"

    function test_noActiveWindow() {
        compare(A.appMenuModel(null, null), []);
        compare(A.appMenuModel("", "x"), []);
        compare(A.displayName(null), "Desktop");
    }

    function test_appMenuItems() {
        var m = A.appMenuModel("firefox", "Mozilla Firefox");
        compare(m.map(function (i) { return i.label; }),
                ["Hide Firefox", "Hide Others", "", "Quit Firefox"]);
        compare(m.map(function (i) { return i.separator; }), [false, false, true, false]);
        compare(m.map(function (i) { return i.action; }), ["hide", "hideOthers", null, "quit"]);
    }

    function test_displayName() {
        compare(A.displayName("org.gnome.Nautilus"), "Nautilus");
        compare(A.displayName("org.kde.dolphin"), "Dolphin");
        compare(A.displayName("code"), "Visual Studio Code");
        compare(A.displayName("org.quickshell"), "System Settings");
        compare(A.displayName("firefox"), "Firefox");
    }

    function test_actionLua() {
        verify(A.actionLua("hide", "firefox").indexOf("special:hidden") >= 0);
        verify(A.actionLua("hideOthers", "firefox").indexOf("~=") >= 0);
        verify(A.actionLua("quit", "firefox").indexOf("window.close") >= 0);
        compare(A.actionLua(null, "firefox"), null);
        // Hostile class names must never reach the Lua source.
        compare(A.actionLua("quit", 'x"]]; os.execute("id") --'), null);
    }
}
