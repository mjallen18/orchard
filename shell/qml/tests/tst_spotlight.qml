import QtQuick
import QtTest
import "../lib/spotlight.js" as S

TestCase {
    name: "Spotlight"

    function ids(list) { return list.map(function (x) { return x.key; }); }

    function test_classify() {
        var c = S.classify("nixos.org");
        compare(c.url, "https://nixos.org"); verify(!c.maths);
        compare(S.classify("https://x.y/z").url, "https://x.y/z");
        compare(S.classify("nixos.org/a/b").url, "https://nixos.org/a/b");
        verify(S.classify("5 km in mi").maths);
        verify(S.classify("km in mi").maths);
        verify(S.classify("sqrt(2)*pi").maths);
        var f = S.classify("firefox");
        verify(!f.maths); compare(f.url, null);
        var p = S.classify("  pi ");
        compare(p.text, "pi"); verify(p.maths);
        compare(S.classify("two words.org").url, null);
        compare(S.classify("report.pdf").url, null);
        compare(S.classify("notes.md").url, null);
        compare(S.classify("github.io").url, "https://github.io");
        compare(S.classify("example.co.uk/x").url, "https://example.co.uk/x");
    }
    function test_rankApps() {
        var apps = [
            {key: "firefox", name: "Firefox", genericName: "Web Browser", keywords: [], exec: "firefox"},
            {key: "files", name: "Files", genericName: "", keywords: ["folder"], exec: "nautilus"},
            {key: "alarm", name: "Alarm", genericName: "Fire Alarm", keywords: [], exec: "alarm"},
            {key: "hidden", name: "Fixer", genericName: "", keywords: [], exec: "x", noDisplay: true}];
        var now = 1000000000, h = 3600000;
        compare(ids(S.rankApps(apps, "fi", {}, now, 10)), ["files", "firefox", "alarm"]);
        compare(ids(S.rankApps(apps, "fi", {firefox: now - h}, now, 10)), ["firefox", "files", "alarm"]);
        compare(ids(S.rankApps(apps, "older", {}, now, 10)), ["files"]);
        compare(ids(S.rankApps(apps, "fox", {}, now, 10)), ["firefox"]);
        compare(ids(S.rankApps(apps, "Fixer", {}, now, 10)), []);
        compare(S.rankApps(apps, "fi", {}, now, 1).length, 1);
        compare(S.rankApps(apps, "", {}, now, 10).length, 0);
    }
    function test_rankAppsExecBasename() {
        var apps = [{key: "ff", name: "Browser", genericName: "", keywords: [], exec: "/nix/store/abc123-firefox-1/bin/firefox %u"},
                    {key: "env", name: "Wrapped", genericName: "", keywords: [], exec: "env FOO=bar GDK=1 /nix/store/h4sh-tool/bin/mytool --x %F"}];
        var now = 1000000000;
        compare(ids(S.rankApps(apps, "fire", {}, now, 10)), ["ff"]);
        compare(ids(S.rankApps(apps, "store", {}, now, 10)), []);
        compare(ids(S.rankApps(apps, "nix", {}, now, 10)), []);
        compare(ids(S.rankApps(apps, "bin", {}, now, 10)), []);
        compare(ids(S.rankApps(apps, "abc123", {}, now, 10)), []);
        compare(ids(S.rankApps(apps, "mytool", {}, now, 10)), ["env"]);
        compare(ids(S.rankApps(apps, "foo", {}, now, 10)), []);
        compare(S.execName("env A=1 /usr/bin/x %U"), "x");
        compare(S.execName(""), "");
    }
    function test_qalcResult() {
        compare(S.qalcResult("2+2", "4\n"), "4");
        compare(S.qalcResult("5 km to mi", "3 mi + 188 yd + 2.393700787 in\n"), "3 mi + 188 yd + 2.393700787 in");
        compare(S.qalcResult("20 usd to eur", "€17.5778\n"), "€17.5778");
        compare(S.qalcResult("1/0", "1 / 0\n"), null);
        compare(S.qalcResult("x+1", "x + 1\n"), null);
        compare(S.qalcResult("a", ""), null);
        compare(S.qalcResult("a", "error: bad\n"), null);
        compare(S.qalcResult("a", "warning: x\n"), null);
        compare(S.qalcResult("1/3", "≈ 0.3333\n"), "0.3333");
        compare(S.qalcResult("1+1", "= 2\n"), "2");
    }
    function test_qalcInput() {
        compare(S.qalcInput("5 km in mi"), "5 km to mi");
        compare(S.qalcInput("3 days IN hours"), "3 days to hours");
        compare(S.qalcInput("sin(2)"), "sin(2)");
        compare(S.qalcInput("pi"), "pi");
    }
    // Synthetic superset of `localsearch search` output (header, colour codes,
    // snippet lines); same text as fixtures/localsearch.txt. Real 3.12 output,
    // checked 2026-12-08, is just one file:// URI per line.
    readonly property string sample:
        "Results:\n  \x1b[1mfile:///home/alice/Documents/My%20Notes/plan%20b.txt\x1b[0m\n" +
        "    ...meeting notes about the plan...\n  file:///home/alice/Documents/report.pdf\n" +
        "  file:///home/alice/Documents/My%20Notes/plan%20b.txt\n  file:///home/alice/Music/plan.mp3\n"
    function test_parseFiles() {
        var f = S.parseFiles(sample, 10);
        compare(f.length, 3);
        compare(f[0].path, "/home/alice/Documents/My Notes/plan b.txt");
        compare(f[0].name, "plan b.txt");
        compare(f[0].folder, "/home/alice/Documents/My Notes");
        compare(f[1].name, "report.pdf");
        compare(S.parseFiles(sample, 2).length, 2);
        compare(S.parseFiles(sample).length, 3);
        compare(S.parseFiles("nothing here", 5).length, 0);
    }
    function test_sectionsTopHit() {
        var apps = [{key: "pi-app", name: "Pi", icon: "i"}];
        var files = [{path: "/a/f.txt", name: "f.txt", folder: "/a"}];
        var s = S.sections({text: "pi", url: null}, apps, "3.14", files);
        compare(s.map(function (x) { return x.title; }),
                ["Top Hit", "Calculator", "Documents", "Search the Web"]);
        compare(s[0].items[0].id, "app:pi-app");
        compare(s[1].items[0].id, "maths");
        s = S.sections({text: "nixos.org", url: "https://nixos.org"}, apps, null, []);
        compare(s[0].items[0].kind, "url"); compare(s[0].items[0].id, "url");
        compare(s[1].title, "Applications");
        s = S.sections({text: "zz", url: null}, [], null, files);
        compare(s[0].title, "Top Hit"); compare(s[0].items[0].id, "file:/a/f.txt");
        compare(s.map(function (x) { return x.title; }), ["Top Hit", "Search the Web"]);
        var last = s[s.length - 1].items[0];
        compare(last.id, "web"); compare(last.kind, "web");
        compare(S.sections({text: "", url: null}, apps, null, files), []);
    }
    function test_mergeKeepsSelection() {
        var items = [{id: "app:x"}, {id: "file:/a"}];
        compare(S.mergeSelection("file:/a", items, true), 1);
        compare(S.mergeSelection("file:/a", items, false), 0);
        compare(S.mergeSelection("gone", items, true), 0);
        compare(S.mergeSelection(null, items, true), 0);
        compare(S.flatten([{items: [1, 2]}, {items: [3]}]), [1, 2, 3]);
    }
    function test_acceptAnswer() {
        verify(S.acceptAnswer(3, 3));
        verify(!S.acceptAnswer(2, 3));
    }
    function test_argvSafeQueries() {
        var qs = ['a"b', "a\\b", "$(rm -rf ~)", "-v", new Array(301).join("x")];
        for (var i = 0; i < qs.length; i++) {
            var c = S.classify(qs[i]);
            compare(S.webUrl(qs[i]), "https://duckduckgo.com/?q=" + encodeURIComponent(qs[i]));
            var s = S.sections(c, [], null, []);
            var web = s[s.length - 1].items[0];
            verify(web.label.indexOf(qs[i]) >= 0);
        }
    }
    function test_recents() {
        compare(S.parseRecents("{bad"), {});
        compare(S.parseRecents('{"a":"x","b":5}'), {b: 5});
        compare(S.parseRecents("[1]"), {});
        var r = {};
        for (var i = 0; i < 50; i++) r["k" + i] = i + 1;
        var r2 = S.recordLaunch(r, "new", 1000);
        compare(Object.keys(r2).length, 50);
        verify(r2["k0"] === undefined); compare(r2["new"], 1000);
        compare(Object.keys(r).length, 50); verify(r["k0"] !== undefined);
        compare(S.parseRecents(S.serializeRecents(r2)), r2);
    }
    function test_appRowsLabels() {
        var apps = [{key: "firefox", name: "Firefox", genericName: "", keywords: [], exec: "firefox"}];
        var rows = S.appRows(S.rankApps(apps, "fire", {}, 1000, 5), apps);
        compare(rows.length, 1); compare(rows[0].name, "Firefox");
        var secs = S.sections(S.classify("fire"), rows.map(function (r) { return {key: r.key, name: r.name, icon: ""}; }), null, []);
        compare(secs[0].items[0].label, "Firefox");
    }
}
