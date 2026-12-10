import QtQuick
import QtTest
import "../lib/dock.js" as D

TestCase {
    name: "Dock"

    function test_settingsWindowKey() {
        var e = [{ id: "org.quickshell", startupClass: "" }, { id: "orchard-settings", startupClass: "" }];
        compare(D.appKey("org.quickshell", e), "orchard-settings");
        compare(D.appKey("org.quickshell", [{ id: "org.quickshell", startupClass: "" }]), "org.quickshell");
        compare(D.appKey("firefox", e), "firefox");
    }

    function test_matchEntry() {
        var e = [{id: "firefox"}, {id: "com.mitchellh.ghostty"}, {id: "codium", startupClass: "VSCodium"},
                 {id: "claude-desktop", startupClass: ""}, {id: "org.gnome.Nautilus"}];
        compare(D.matchEntry("firefox", e), "firefox");
        compare(D.matchEntry("com.mitchellh.ghostty", e), "com.mitchellh.ghostty");
        compare(D.matchEntry("VSCodium", e), "codium");
        compare(D.matchEntry("com.anthropic.Claude", e), "claude-desktop");
        compare(D.matchEntry("org.gnome.nautilus", e), "org.gnome.Nautilus");
        compare(D.matchEntry("nothing-here", e), null);
    }
    function test_unknownAppStillListed() {
        var s = D.sections([], [{address: "0x1", appKey: "weird.app", workspace: "1", focusHistoryId: 0}]);
        compare(s.running.length, 1);
        compare(s.running[0].key, "weird.app");
    }
    function test_pinnedRunningAppOnce() {
        var s = D.sections(["firefox"], [{address: "0x1", appKey: "firefox", workspace: "1", focusHistoryId: 0}]);
        compare(s.pinned.length, 1); verify(s.pinned[0].running); compare(s.running.length, 0);
    }
    function test_minimizedAndHidden() {
        var w = [{address: "0x2", appKey: "a", workspace: "special:minimized", focusHistoryId: 1},
                 {address: "0x1", appKey: "b", workspace: "special:hidden", focusHistoryId: 0}];
        var s = D.sections([], w);
        compare(s.minimized.map(x => x.address), ["0x2"]);
        verify(s.running.every(a => a.hidden));
    }
    function test_nextWindowSingleAndForeign() {
        var w = [{address: "0x5", appKey: "a", focusHistoryId: 3}, {address: "0x3", appKey: "a", focusHistoryId: 1},
                 {address: "0x9", appKey: "b", focusHistoryId: 0}];
        compare(D.nextWindow(w, "a", "0x9"), "0x3");
        compare(D.nextWindow(w, "a", "0x3"), "0x5");
        compare(D.nextWindow(w, "a", "0x5"), "0x3");
        compare(D.nextWindow(w, "b", "0x9"), "0x9");
        compare(D.nextWindow(w, "zzz", "0x9"), null);
    }
    function test_nextWindowSkipsParked() {
        var w = [{address: "0x1", appKey: "a", focusHistoryId: 1, workspace: "1"},
                 {address: "0x2", appKey: "a", focusHistoryId: 0, workspace: "special:minimized"}];
        compare(D.nextWindow(w, "a", "0x9"), "0x1");
        compare(D.nextWindow(w, "a", "0x1"), "0x1");
        var c = [{address: "0x1", appKey: "a", focusHistoryId: 0, workspace: "1"},
                 {address: "0x2", appKey: "a", focusHistoryId: 1, workspace: "special:hidden"},
                 {address: "0x3", appKey: "a", focusHistoryId: 2, workspace: "2"}];
        compare(D.nextWindow(c, "a", "0x1"), "0x3");
        compare(D.nextWindow(c, "a", "0x3"), "0x1");
        var p = [{address: "0x1", appKey: "a", focusHistoryId: 1, workspace: "special:hidden"},
                 {address: "0x2", appKey: "a", focusHistoryId: 0, workspace: "special:minimized"}];
        compare(D.nextWindow(p, "a", ""), "0x2");
        compare(D.nextWindow(p, "a", "0x2"), "0x1");
    }
    function test_nextWindowNumericOrder() {
        var w = [{address: "0x10", appKey: "a", focusHistoryId: 0}, {address: "0x9", appKey: "a", focusHistoryId: 1}];
        compare(D.nextWindow(w, "a", "0x9"), "0x10");
        compare(D.nextWindow(w, "a", "0x10"), "0x9");
    }
    function test_pinEditsAreSafe() {
        compare(D.reorder(["a", "b", "c"], 0, 2), ["b", "c", "a"]);
        compare(D.reorder(["a", "b"], 5, -3), ["b", "a"]);
        compare(D.pin(["a", "b"], "c", 1), ["a", "c", "b"]);
        compare(D.pin(["a", "b"], "a", 99), ["b", "a"]);
        compare(D.pin(["a"], "c"), ["a", "c"]);
        compare(D.unpin(["a", "b"], "a"), ["b"]);
        compare(D.unpin(["a"], "zzz"), ["a"]);
    }
    function test_noMutation() {
        var p = ["a", "b"];
        D.reorder(p, 0, 1); D.pin(p, "c", 0); D.unpin(p, "a");
        compare(p, ["a", "b"]);
        var s = D.parseState("");
        s.pins.push("zz");
        verify(D.DEFAULT_PINS.indexOf("zz") === -1);
        compare(D.DEFAULT_PINS.length, 7);
    }
    function test_iconSizeState() {
        compare(D.parseState("").iconSize, D.ICON_SIZE_DEFAULT);
        compare(D.parseState('{"iconSize": 64}').iconSize, 64);
        compare(D.parseState('{"iconSize": 500}').iconSize, D.ICON_SIZE_MAX);
        compare(D.parseState('{"iconSize": 2}').iconSize, D.ICON_SIZE_MIN);
        compare(D.parseState('{"iconSize": "big"}').iconSize, D.ICON_SIZE_DEFAULT);
        compare(D.clampIconSize(55.6), 56);
    }

    function test_parseStateBadInput() {
        compare(D.parseState("").pins, D.DEFAULT_PINS);
        compare(D.parseState("{nope").magnify, false);
        var s = D.parseState('{"pins": ["x", 3, "", "x", "y"], "autohide": true}');
        compare(s.pins, ["x", "y"]); compare(s.autohide, true); compare(s.magnify, false);
        compare(D.parseState('{"pins": "firefox"}').pins, D.DEFAULT_PINS);
        compare(D.parseState(D.serializeState({pins: ["a"], magnify: true, autohide: false})).magnify, true);
    }
    function test_magnify() {
        compare(D.magnify(0, 1.6, 3), 1.6);
        compare(D.magnify(3, 1.6, 3), 1);
        compare(D.magnify(10, 1.6, 3), 1);
        fuzzyCompare(D.magnify(1.5, 1.6, 3), 1.3, 1e-9);
    }
    function test_minimizeRequest() {
        compare(D.minimizeRequest("b2c9353fb510,1"), "0xb2c9353fb510");
        compare(D.minimizeRequest("0xabc,1"), "0xabc");
        compare(D.minimizeRequest("abc,0"), "");
        compare(D.minimizeRequest("abc"), "");
        compare(D.minimizeRequest('1" }) os.execute("x,1'), "");
        compare(D.minimizeRequest(undefined), "");
        compare(D.minimizeLua("0xabc"),
                'hl.dispatch(hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = "address:0xabc" }))');
        compare(D.minimizeLua("nope"), "");
    }
    function test_luaRejectsBadAddress() {
        compare(D.focusLua("0xabc"), 'hl.dispatch(hl.dsp.focus({ window = "address:0xabc" })) '
                + 'hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = "address:0xabc" }))');
        compare(D.focusLua('0x1" }) os.execute("x'), "");
        verify(D.restoreLua("0xabc", 3).indexOf('workspace = 3') !== -1);
        verify(D.restoreLua("0xabc", "special:x").indexOf('workspace = "special:x"') !== -1);
        compare(D.restoreLua("nope", 3), "");
    }
    function test_menuModel() {
        var m = D.menuModel({key: "firefox", pinned: true, running: true, windows: ["0x1"]}, {"0x1": "Tab"});
        compare(m[0].label, "Tab");
        verify(m.some(i => i.label === "Quit"));
        var opts = m.filter(i => i.label === "Options")[0];
        compare(opts.children[0].label, "Remove from Dock");
        var idle = D.menuModel({key: "codium", pinned: true, running: false, windows: []}, {});
        verify(!idle.some(i => i.label === "Quit"));
        verify(idle.some(i => i.label === "Open"));
    }
    function test_menuHelpers() {
        compare(D.actionKind({pin: "a"}), "pin");
        compare(D.actionKind(null), "");
        var w = [{address: "0x1", appKey: "ff", appId: "firefox", title: "T", workspace: "1", focusHistoryId: 1},
                 {address: "0x2", appKey: "ff", appId: "firefox", title: "U", workspace: "special:hidden", focusHistoryId: 0}];
        compare(D.titleMap(w)["0x2"], "U");
        compare(D.appClass(w, "ff"), "firefox");
        compare(D.appClass(w, "zz"), "");
        var lua = D.showAllLua(w, "ff", 3);
        verify(lua.indexOf("address:0x2") >= 0);
        verify(lua.indexOf("workspace = 3") >= 0);
        verify(lua.indexOf("workspace = 1") < 0);
        compare(D.showAllLua(w, "zz", 3), "");
    }
    function test_layoutItems() {
        var sec = {pinned: [{key: "a"}], running: [], minimized: []};
        compare(D.layoutItems(sec, false).length, 1);
        sec.running = [{key: "b"}];
        compare(D.layoutItems(sec, false).map(i => i.kind), ["app", "sep", "app"]);
        compare(D.layoutItems(sec, true).map(i => i.kind), ["app", "sep", "app", "sep", "trash"]);
        sec.minimized = [{address: "0x2", appKey: "x", title: "t"}, {address: "0x1", appKey: "y"}];
        var k = D.layoutItems(sec, true);
        compare(k.map(i => i.kind), ["app", "sep", "app", "sep", "min", "min", "trash"]);
        compare(k[4].window, {address: "0x2", appKey: "x"});
        compare(D.layoutItems(sec, false).map(i => i.kind), ["app", "sep", "app", "sep", "min", "min"]);
        compare(D.layoutItems({pinned: [], running: [], minimized: []}, true).map(i => i.kind), ["sep", "trash"]);
    }
    function test_restCentres() {
        var r = D.restCentres([{kind: "app"}, {kind: "sep"}, {kind: "app"}], 48, 1, 4);
        compare(r.centres, [24, 52.5, 81]);
        compare(r.total, 105);
        compare(D.restCentres([], 48, 1, 4).total, 0);
        var m = D.restCentres([{kind: "min"}, {kind: "trash"}], 48, 1, 4, 64);
        compare(m.centres, [32, 64 + 4 + 24]);
        compare(m.total, 116);
    }
    function test_thumbSize() {
        compare(D.thumbSize(1920, 1080, 64, 48), {width: 64, height: 36});
        compare(D.thumbSize(0, 0, 64, 48), {width: 64, height: 48});
        compare(D.thumbSize(100, 400, 64, 48), {width: 12, height: 48});
    }
    function test_pruneLaunches() {
        var l = {a: 1000, b: 1000, c: 9000};
        var out = D.pruneLaunches(l, [{appKey: "a"}], 12000, 10000);
        compare(Object.keys(out), ["c"]);
        compare(Object.keys(D.pruneLaunches({}, [], 0, 1)).length, 0);
    }
    function test_dropIndex() {
        compare(D.dropIndex(0, [24, 76, 128]), 0);
        compare(D.dropIndex(80, [24, 76, 128]), 2);
        compare(D.dropIndex(500, [24, 76, 128]), 3);
        compare(D.dropIndex(10, []), 0);
    }
    function test_classifyDrop() {
        // slab top 100, icon 48, pinned area x 0..300
        compare(D.classifyDrop(100, 90, 100, 48, 0, 300, true), "reorder");
        compare(D.classifyDrop(100, 90, 100, 48, 0, 300, false), "pin");
        compare(D.classifyDrop(100, 52, 100, 48, 0, 300, true), "reorder");
        compare(D.classifyDrop(100, 51, 100, 48, 0, 300, true), "unpin");
        compare(D.classifyDrop(900, 0, 100, 48, 0, 300, true), "unpin");
        compare(D.classifyDrop(100, 0, 100, 48, 0, 300, false), "cancel");
        compare(D.classifyDrop(400, 120, 100, 48, 0, 300, true), "cancel");
        compare(D.classifyDrop(-1, 120, 100, 48, 0, 300, false), "cancel");
    }
}
