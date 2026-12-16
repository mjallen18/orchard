import QtQuick
import QtTest
import "../lib/lock.js" as L

TestCase {
    name: "Lock"

    function test_lockGroupsDropsBeforeLockStart() {
        var h = [{id: "a", key: "k", appName: "A", appIcon: "", urgency: "normal", time: 999}];
        compare(L.lockGroups(h, 1000, false).length, 0);
    }
    function test_lockGroupsKeepsAtAndAfterLockStart() {
        var h = [
            {id: "a", key: "k1", appName: "A", appIcon: "", urgency: "normal", time: 1000},
            {id: "b", key: "k2", appName: "B", appIcon: "", urgency: "normal", time: 5000},
            {id: "c", key: "k3", appName: "C", appIcon: "", urgency: "normal", time: 9e15}
        ];
        compare(L.lockGroups(h, 1000, false).length, 3);
    }
    function test_lockGroupsCountsSameKey() {
        var h = [
            {id: "a", key: "k", appName: "A", appIcon: "i1", urgency: "normal", time: 2000},
            {id: "b", key: "k", appName: "A", appIcon: "i2", urgency: "normal", time: 3000},
            {id: "c", key: "other", appName: "O", appIcon: "", urgency: "normal", time: 2500}
        ];
        var g = L.lockGroups(h, 1000, false);
        compare(g.length, 2);
        compare(g[0].gkey, "k");
        compare(g[0].count, 2);
        compare(g[0].time, 3000);
        compare(g[0].appIcon, "i2");
        compare(g[1].gkey, "other");
        compare(g[1].count, 1);
    }
    function test_lockGroupsOrderedNewestFirst() {
        var h = [
            {id: "a", key: "old", appName: "Old", appIcon: "", urgency: "normal", time: 1500},
            {id: "b", key: "new", appName: "New", appIcon: "", urgency: "normal", time: 4000}
        ];
        var g = L.lockGroups(h, 1000, false);
        compare(g[0].gkey, "new");
        compare(g[1].gkey, "old");
    }
    function test_lockGroupsFocusKeepsOnlyCritical() {
        var h = [
            {id: "a", key: "n", appName: "N", appIcon: "", urgency: "normal", time: 2000},
            {id: "b", key: "c", appName: "C", appIcon: "", urgency: "critical", time: 2000}
        ];
        var g = L.lockGroups(h, 1000, true);
        compare(g.length, 1);
        compare(g[0].gkey, "c");
    }
    function test_lockGroupsEmpty() {
        compare(L.lockGroups([], 0, false).length, 0);
    }
    function test_countLabel() {
        compare(L.countLabel(1), "1 notification");
        compare(L.countLabel(3), "3 notifications");
    }
    function test_dateLine() {
        compare(L.dateLine(new Date(2026, 11, 8, 23, 59)), "Tuesday 8 December");
        compare(L.dateLine(new Date(2026, 11, 9, 0, 0)), "Wednesday 9 December");
    }
    function test_timeText() {
        compare(L.timeText(new Date(2026, 0, 1, 9, 41)), "9:41");
        compare(L.timeText(new Date(2026, 0, 1, 0, 5)), "12:05");
        compare(L.timeText(new Date(2026, 0, 1, 12, 0)), "12:00");
        compare(L.timeText(new Date(2026, 0, 1, 23, 59)), "11:59");
    }
    function test_monogram() {
        compare(L.monogram("alice"), "A");
        compare(L.monogram(""), "");
    }
    function test_capsLockOn() {
        verify(L.capsLockOn('{"keyboards":[{"capsLock":false},{"capsLock":true}]}'));
        verify(!L.capsLockOn('{"keyboards":[]}'));
        verify(!L.capsLockOn("nope"));
    }
    function test_accountNameFollowsTheSignedInUser() {
        var users = [{name: "alice", displayName: "Alice"}, {name: "bob", displayName: "Bob B"}];
        compare(L.accountName(users, "bob", "alice", "Alice"), "Bob B");
        compare(L.accountName(users, "alice", "alice", "Alice"), "Alice");
        compare(L.accountName([], "alice", "alice", "Alice"), "Alice");
        compare(L.accountName([], "carol", "alice", "Alice"), "carol");
        compare(L.accountName([], "", "alice", ""), "alice");
    }
}
