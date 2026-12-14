import QtQuick
import QtTest
import "../lib/forcequit.js" as FQ
import "../lib/hypr.js" as H

TestCase {
    name: "ForceQuit"

    function win(addr, appId, key) {
        return { address: addr, appId: appId, appKey: key || appId };
    }

    function test_apps() {
        var w = [win("0x1", "firefox"), win("0x2", "org.gnome.Nautilus"), win("0x3", "firefox"),
                 win("0x4", "org.quickshell", "orchard-settings"), win("0x5", "")];
        var names = { firefox: "Firefox", "org.gnome.Nautilus": "Files" };
        var rows = FQ.apps(w, function (key, cls) { return names[cls] || ""; });
        // One row per app, by name; the shell's own window and classless ones left out.
        compare(rows.map(function (r) { return r.name; }), ["Files", "Firefox"]);
        compare(rows[1].appClass, "firefox");
        // No name: the class stands in.
        compare(FQ.apps([win("0x1", "xterm")], null)[0].name, "xterm");
        compare(FQ.apps(null, null), []);
    }

    function test_keepSelection() {
        var rows = [{ appClass: "a" }, { appClass: "b" }];
        compare(FQ.keepSelection(rows, "b"), "b");
        compare(FQ.keepSelection(rows, "gone"), "");
    }

    function test_escalate() {
        var w = [win("0x1", "hung"), win("0x2", "slow")];
        var r = FQ.escalate({ hung: 0, slow: 2000, quit: 0 }, w, FQ.GRACE_MS);
        // Past its grace and still there: SIGKILL. Within it: still waiting.
        // Windows gone: it quit, so it is dropped.
        compare(r.kill, ["hung"]);
        compare(r.pending, { slow: 2000 });
        compare(FQ.escalate({}, w, 0), { kill: [], pending: {} });
    }

    function test_confirmTitle() {
        compare(FQ.confirmTitle("Firefox"), "Do you want to force “Firefox” to quit?");
    }

    // The sheet's calls are well-formed window actions.
    function test_actions() {
        compare(H.call(["terminate", "firefox"]), 'orchard.terminate("firefox")');
        compare(H.call(["kill", "firefox"]), 'orchard.kill("firefox")');
        compare(H.call(["kill", ""]), "");
    }
}
