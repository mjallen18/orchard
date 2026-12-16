import QtQuick
import QtTest
import "../lib/fullscreen.js" as F

TestCase {
    name: "fullscreen"

    readonly property var mons: [
        { name: "DP-1", workspace: 1 },
        { name: "DP-2", workspace: 2 }
    ]

    function test_covered_is_per_monitor() {
        var got = F.covered(mons, [{ fullscreen: 2, workspace: 2, mapped: true, hidden: false }]);
        compare(got["DP-2"], true);
        compare(got["DP-1"], undefined);
    }

    function test_only_real_fullscreen_counts() {
        // 1 is a zoomed window: the bar stays visible over it.
        compare(Object.keys(F.covered(mons, [{ fullscreen: 1, workspace: 1 }])).length, 0);
        compare(Object.keys(F.covered(mons, [{ fullscreen: 0, workspace: 1 }])).length, 0);
    }

    function test_hidden_or_unmapped_or_other_workspace() {
        compare(Object.keys(F.covered(mons, [{ fullscreen: 2, workspace: 1, hidden: true }])).length, 0);
        compare(Object.keys(F.covered(mons, [{ fullscreen: 2, workspace: 1, mapped: false }])).length, 0);
        // On a workspace no monitor is showing.
        compare(Object.keys(F.covered(mons, [{ fullscreen: 2, workspace: 7 }])).length, 0);
    }

    function test_timings() {
        verify(F.REVEAL_DWELL_MS > 0);
        verify(F.HIDE_DELAY_MS > F.REVEAL_DWELL_MS);
    }
}
