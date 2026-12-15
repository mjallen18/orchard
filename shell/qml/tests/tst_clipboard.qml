import QtQuick
import QtTest
import "../lib/clipboard.js" as C

TestCase {
    name: "clipboard"

    function test_trigger() {
        compare(C.trigger("clipboard"), "");
        compare(C.trigger("clip "), "");
        compare(C.trigger("clip hello  world"), "hello  world");
        compare(C.trigger("Clipboard foo"), "foo");
        compare(C.trigger("clip"), null);
        compare(C.trigger("clipgrab"), null);
        compare(C.trigger(""), null);
        compare(C.trigger(undefined), null);
    }

    function test_parse() {
        var e = C.parseList("12\thello world\n11\t[[ binary data 12 KiB png 100x100 ]]\njunk\n\n10\t\ttabbed");
        compare(e.length, 3);
        compare(e[0].id, "12");
        verify(!e[0].binary);
        verify(e[1].binary);
        compare(e[2].preview, "tabbed");
        compare(C.parseList(null).length, 0);
    }

    function test_filter_items() {
        var e = C.parseList("3\tFoo bar\n2\tbaz\n1\tfoo baz");
        compare(C.filter(e, "").length, 3);
        compare(C.filter(e, "FOO baz").map(x => x.id), ["1"]);
        compare(C.filter(e, "", 2).length, 2);
        var it = C.items(C.parseList("5\t[[ binary data 1 KiB png 2x2 ]]\n4\ttext"));
        compare(it[0].kind, "clip");
        compare(it[0].detail, "Image");
        compare(it[0].label, "1 KiB png 2x2");
        compare(it[1].id, "clip:4");
        compare(it[1].payload, "4");
    }

    function test_off() {
        compare(C.offItems().length, 1);
        compare(C.offItems()[0].kind, "clipoff");
    }

    function test_argv() {
        compare(C.copyArgv("42").slice(3), ["sh", "42"]);
        compare(C.copyArgv("4; rm"), []);
        compare(C.watchArgvs().length, 2);
        compare(C.listArgv(), ["cliphist", "list"]);
    }
}
