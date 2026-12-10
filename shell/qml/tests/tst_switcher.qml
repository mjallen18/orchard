import QtQuick
import QtTest
import "../lib/switcher.js" as S

TestCase {
    name: "Switcher"

    function w(addr, key, ws, fh) {
        return {address: addr, appId: key, appKey: key, title: key, workspace: ws, focusHistoryId: fh};
    }
    function run(st, evs, count) {
        var r = null;
        for (var i = 0; i < evs.length; i++) {
            r = S.step(st, evs[i], count);
            st = r.state;
        }
        return r;
    }

    function test_order() {
        var wins = [w("0x1", "a", "1", 4), w("0x2", "b", "1", 0), w("0x3", "a", "2", 1),
                    w("0x4", "c", "1", 2), w("0x5", "b", "1", 5)];
        var o = S.order(wins, "");
        compare(o.map(e => e.key), ["b", "a", "c"]);
        compare(o[1].address, "0x3");
        compare(o[0].address, "0x2");
        verify(!o[0].parked);
        // The focused app goes first even against focusHistoryId.
        o = S.order(wins, "0x4");
        compare(o.map(e => e.key), ["c", "b", "a"]);
        compare(o[0].address, "0x4");
        // Unknown focused address: pure recency.
        compare(S.order(wins, "0xdead").map(e => e.key), ["b", "a", "c"]);
    }
    function test_orderEdgeCases() {
        compare(S.order([], "").length, 0);
        compare(S.order(null, "").length, 0);
        compare(S.order([w("0x1", "a", "1", 0)], "0x1").length, 1);
        var o = S.order([w("0x1", "a", "special:minimized", 0), w("0x2", "a", "special:hidden", 1),
                         w("0x3", "weird.app", "1", 2), w("0x4", "b", "special:hidden", 3), w("0x5", "b", "1", 4)], "");
        compare(o.map(e => e.key), ["a", "weird.app", "b"]);
        verify(o[0].parked);
        verify(!o[1].parked);
        verify(!o[2].parked);
    }
    function test_machineTapAndCycle() {
        var r = S.step(S.initial(), "next", 3);
        compare(r.state.phase, "pending");
        compare(r.state.index, 1);
        compare(r.action, null);
        r = S.step(r.state, "release", 3);
        compare(r.action, "commit");
        compare(r.index, 1);
        compare(r.state.phase, "idle");
        compare(r.state.index, 0);
        r = run(S.initial(), ["next", "showTimer"], 3);
        compare(r.action, "show");
        compare(r.state.phase, "shown");
        r = run(r.state, ["next", "next"], 3);
        compare(r.state.index, 0);
        compare(r.state.phase, "shown");
        r = S.step(r.state, "prev", 3);
        compare(r.state.index, 2);
        // count 1: first next stays on index 0
        r = S.step(S.initial(), "next", 1);
        compare(r.state.phase, "pending");
        compare(r.state.index, 0);
        // showTimer is ignored when idle
        r = S.step(S.initial(), "showTimer", 3);
        compare(r.state.phase, "idle");
        compare(r.action, null);
    }
    function test_machineEscAndEmpty() {
        var r = run(S.initial(), ["next", "next"], 4);
        r = S.step(r.state, "esc", 4);
        compare(r.action, "cancel");
        compare(r.index, 2);
        compare(r.state.phase, "idle");
        r = S.step(S.initial(), "next", 0);
        compare(r.state.phase, "idle");
        compare(r.action, null);
    }
    function test_machineFocusLostAndTimeout() {
        var r = run(S.initial(), ["next", "showTimer"], 3);
        r = S.step(r.state, "focusLost", 3);
        compare(r.action, "commit");
        compare(r.index, 1);
        compare(r.state.phase, "idle");
        r = S.step(S.step(S.initial(), "next", 3).state, "timeout", 3);
        compare(r.action, "commit");
        compare(r.index, 1);
        // events in idle do nothing
        r = S.step(S.initial(), "release", 3);
        compare(r.action, null);
    }
    function test_orderPrefersVisibleWindow() {
        // Most recent window is minimised but another is visible: the entry
        // targets the visible one.
        var o = S.order([w("0x1", "a", "special:minimized", 0), w("0x2", "a", "1", 3)], "");
        compare(o[0].address, "0x2");
        verify(!o[0].parked);
        // Only parked windows: the most recent parked one.
        o = S.order([w("0x1", "a", "special:minimized", 2), w("0x2", "a", "special:hidden", 1)], "");
        compare(o[0].address, "0x2");
        verify(o[0].parked);
    }
    function test_commitLua() {
        var focus = (a) => 'hl.dispatch(hl.dsp.focus({ window = "address:' + a + '" })) '
            + 'hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = "address:' + a + '" }))';
        var restore = (a) => 'hl.dispatch(hl.dsp.window.move({ workspace = 1, follow = false, window = "address:' + a + '" })) ' + focus(a);
        // Visible: focus only, even with a minimised sibling.
        compare(S.commitLua({key: "a", address: "0x3", parked: false}, 1,
                            [w("0x1", "a", "special:minimized", 0), w("0x3", "a", "1", 1)]), focus("0x3"));
        compare(S.commitLua({key: "a", address: "0x3", parked: false}, 1, []), focus("0x3"));
        // Minimised only: restore just entry.address.
        compare(S.commitLua({key: "a", address: "0x1", parked: true}, 1,
                            [w("0x1", "a", "special:minimized", 0), w("0x2", "a", "special:minimized", 1)]),
                restore("0x1") + " " + focus("0x1"));
        // Any hidden window: restore every hidden window of the app (not other apps, not minimised).
        compare(S.commitLua({key: "a", address: "0x1", parked: true}, 1,
                            [w("0x1", "a", "special:hidden", 0), w("0x2", "a", "special:hidden", 1),
                             w("0x3", "a", "special:minimized", 2), w("0x4", "b", "special:hidden", 3)]),
                restore("0x1") + " " + restore("0x2") + " " + focus("0x1"));
        // Null workspace: no restore, focus only.
        compare(S.commitLua({key: "a", address: "0x1", parked: true}, null,
                            [w("0x1", "a", "special:hidden", 0)]), focus("0x1"));
        compare(S.commitLua(null, 1, []), "");
    }
}
