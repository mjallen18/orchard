import QtQuick
import QtTest
import "../lib/notifications.js" as N

TestCase {
    name: "notifications"

    function test_appKeyFallbacks() {
        var entries = [{key: "firefox", name: "Firefox"}, {key: "org.gnome.Nautilus", name: "Files"}];
        compare(N.appKeyFor({desktopEntry: "firefox", appName: "x"}, entries, []), "firefox");
        compare(N.appKeyFor({desktopEntry: "firefox.desktop", appName: ""}, entries, []), "firefox");
        compare(N.appKeyFor({desktopEntry: "", appName: "Files"}, entries, []), "org.gnome.Nautilus");
        compare(N.appKeyFor({desktopEntry: "", appName: "SLACK"}, entries, ["slack"]), "slack");
        compare(N.appKeyFor({desktopEntry: "", appName: "notify-send"}, entries, []), "");
        compare(N.appKeyFor({desktopEntry: "", appName: ""}, entries, []), "");
        compare(N.groupKey({key: "", appName: "Notify-Send"}), "name:notify-send");
        compare(N.groupKey({key: "firefox", appName: "Firefox"}), "firefox");
    }
    function test_bannerTimeout() {
        compare(N.bannerTimeoutMs("normal", -1, 5000), 5000);
        compare(N.bannerTimeoutMs("normal", 0, 5000), 5000);
        compare(N.bannerTimeoutMs("low", 2000, 5000), 2000);
        compare(N.bannerTimeoutMs("normal", 9000, 5000), 5000);
        compare(N.bannerTimeoutMs("critical", 2000, 5000), 0);
    }
    function test_showsBanner() {
        verify(N.showsBanner("normal", false, false));
        verify(!N.showsBanner("normal", true, false));
        verify(N.showsBanner("critical", true, false));
        verify(!N.showsBanner("critical", false, true));
    }
    function test_relativeTime() {
        var t = 1000000000000;
        compare(N.relativeTime(t, t + 59000), "now");
        compare(N.relativeTime(t, t + 120000), "2m ago");
        compare(N.relativeTime(t, t + 3 * 3600000), "3h ago");
        compare(N.relativeTime(t, t + 2 * 86400000), "2d ago");
        compare(N.relativeTime(t + 5000, t), "now");
    }
    function test_upsertReplacesInPlace() {
        var a = {id: 1, summary: "a", time: 1}, b = {id: 2, summary: "b", time: 2};
        var l = N.upsert(N.upsert([], a), b);
        l = N.upsert(l, {id: 1, summary: "a2", time: 3});
        compare(l.length, 2);
        compare(l[1].summary, "a2");
        compare(N.removeId(l, 2).length, 1);
    }
    function test_noMutation() {
        var l = [{id: 1, key: "a", appName: "A", time: 1}];
        var u = N.upsert(l, {id: 2, key: "a", appName: "A", time: 2});
        compare(l.length, 1);
        compare(u.length, 2);
        compare(u[0].id, 2);
        compare(N.removeId(l, 1).length, 0);
        compare(l.length, 1);
        compare(N.removeGroup(u, "a").length, 0);
        compare(u.length, 2);
    }
    function test_trimCapsAndAges() {
        var now = 10 * 86400000, l = [];
        for (var i = 0; i < 120; i++) l.push({id: i, time: now - i * 1000});
        l.push({id: 999, time: now - 8 * 86400000});
        var t = N.trim(l, now, 100, 7 * 86400000);
        compare(t.length, 100);
        verify(t.every(e => e.id !== 999));
        compare(t[0].id, 0);
    }
    function test_groupsNewestFirst() {
        var l = [{id: 3, key: "a", appName: "A", time: 30}, {id: 2, key: "", appName: "B", time: 20}, {id: 1, key: "a", appName: "A", time: 10}];
        var g = N.groups(l);
        compare(g.length, 2);
        compare(g[0].gkey, "a");
        compare(g[0].items.length, 2);
        compare(g[0].items[0].id, 3);
        compare(g[1].gkey, "name:b");
    }
    function test_bannerStacksCap() {
        var b = [];
        for (var i = 0; i < 50; i++) b.push({id: i, key: "k" + (i % 5 < 3 ? "x" : i), appName: "", time: 100 - i});
        var s = N.bannerStacks(b, 3);
        compare(s.length, 3);
        compare(s[0].count, 3);
        compare(s[0].top.id, 0);
    }
    function test_stackIds() {
        var b = [{id: 5, key: "a"}, {id: 4, key: "a"}, {id: 3, key: "b"}, {id: 2, key: "a"}];
        compare(N.stackIds(b, "a", 0).join(), "5,4");
        compare(N.stackIds(b, "a", 1).join(), "2");
        compare(N.stackIds(b, "b", 0).join(), "3");
        compare(N.stackIds(b, "zz", 0).length, 0);
        var s = N.bannerStacks(b, 3);
        compare(s.length, 3);
        compare(s[0].skey, "a#0");
        compare(s[1].skey, "b#0");
        compare(s[2].skey, "a#1");
    }
    function test_parseHistoryGarbage() {
        compare(N.parseHistory("", 0).length, 0);
        compare(N.parseHistory("{not json", 0).length, 0);
        compare(N.parseHistory("{\"a\":1}", 0).length, 0);
        compare(N.parseHistory("[1, null, {\"id\":\"x\"}]", 0).length, 0);
        var ok = N.parseHistory(N.serializeHistory([{id: 1, key: "", appName: "A", appIcon: "", summary: "s", body: "", image: "/tmp/x.png", urgency: "normal", time: 5, live: true}]), 10);
        compare(ok.length, 1);
        compare(ok[0].live, false);
        compare(ok[0].image, "");
        compare(ok[0].urgency, "normal");
        compare(N.parseHistory(N.serializeHistory([{id: 1, appName: "A", summary: "s", time: 10 * 60000}]), 0).length, 0);
    }
    function test_parseHistoryRenumbersNegative() {
        var text = N.serializeHistory([
            {id: 1, key: "", appName: "A", appIcon: "", summary: "s1", body: "", urgency: "normal", time: 5},
            {id: 1, key: "", appName: "A", appIcon: "", summary: "s2", body: "", urgency: "normal", time: 6},
            {id: 7, key: "", appName: "B", appIcon: "", summary: "s3", body: "", urgency: "normal", time: 7}]);
        var l = N.parseHistory(text, 100);
        compare(l.length, 3);
        compare(l.map(e => e.id).join(), "-1,-2,-3");
        compare(l[1].summary, "s2");
        // A new server id (restarts at 1) never replaces a restored entry.
        var u = N.upsert(l.slice(0, 1), {id: 1, summary: "new", time: 50});
        compare(u.length, 2);
        compare(u[0].id, 1);
        compare(u[1].id, -1);
        // Re-serialising and re-parsing keeps ids unique and negative.
        var again = N.parseHistory(N.serializeHistory(u), 100);
        compare(again.map(e => e.id).join(), "-1,-2");
    }
    function test_parseFocusGarbage() {
        verify(N.parseFocus(N.serializeFocus(true)));
        verify(!N.parseFocus(N.serializeFocus(false)));
        verify(!N.parseFocus(""));
        verify(!N.parseFocus("true"));
        verify(!N.parseFocus("{\"on\":\"yes\"}"));
    }
    function test_sanitizeBody() {
        compare(N.sanitizeBody("<b>hi</b> & <i>you</i>"), "<b>hi</b> &amp; <i>you</i>");
        compare(N.sanitizeBody("a<br>b"), "a<br>b");
        compare(N.sanitizeBody("a\nb"), "a<br>b");
        compare(N.sanitizeBody("a\r\nb"), "a<br>b");
        compare(N.sanitizeBody("a<br/>b<BR />c"), "a<br>b<br>c");
        compare(N.sanitizeBody("<a href=\"x\">link</a><img src=\"y\"/>"), "link");
        compare(N.sanitizeBody("1 < 2 > 0"), "1 &lt; 2 &gt; 0");
        compare(N.sanitizeBody("&amp; &lt;"), "&amp; &lt;");
        compare(N.sanitizeBody("&#123; &#x1F; &nope"), "&#123; &#x1F; &amp;nope");
        compare(N.sanitizeBody("<B>x</B> <b class=\"y\">z"), "<B>x</B> z");
        compare(N.sanitizeBody(undefined), "");
        compare(N.sanitizeBody(5), "");
    }

    function test_bannerAllowed() {
        var e = { key: "firefox", appName: "Firefox", urgency: "normal" };
        verify(N.bannerAllowed(e, true, []));
        verify(!N.bannerAllowed(e, false, []));
        verify(!N.bannerAllowed(e, true, ["firefox"]));
        verify(N.bannerAllowed(e, true, ["thunderbird"]));
        // Critical ones get through both.
        var c = { key: "firefox", appName: "Firefox", urgency: "critical" };
        verify(N.bannerAllowed(c, false, ["firefox"]));
        // No desktop entry: muted by the name the app sends.
        var n = { key: "", appName: "notify-send", urgency: "normal" };
        verify(!N.bannerAllowed(n, true, ["notify-send"]));
    }

    function test_appsOf() {
        var h = [
            { key: "firefox", appName: "Firefox", appIcon: "ff", urgency: "normal" },
            { key: "", appName: "notify-send", appIcon: "", urgency: "normal" },
            { key: "firefox", appName: "Firefox", appIcon: "ff", urgency: "normal" }
        ];
        var a = N.appsOf(h, ["firefox", "gone"]);
        compare(a.length, 3);
        compare(a[0].name, "Firefox");
        verify(a[0].muted);
        compare(a[1].name, "gone");
        verify(a[1].muted);
        compare(a[2].key, "notify-send");
        verify(!a[2].muted);
    }
}
