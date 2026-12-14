import QtQuick
import QtTest
import "../lib/hypr.js" as H

TestCase {
    name: "Hypr"

    function test_calls() {
        compare(H.call(["focus", "0xabc"]), 'orchard.focus("address:0xabc")');
        compare(H.call(["restore", "0xabc", 3]), 'orchard.restore("address:0xabc", 3)');
        compare(H.call(["move", "0xabc", "special:x"]), 'orchard.move("address:0xabc", "special:x")');
        compare(H.call(["park", "0x1", "minimized"]), 'orchard.park("address:0x1", "minimized")');
        compare(H.call(["hide_others", "firefox"]), 'orchard.hide_others("firefox")');
        compare(H.call(["workspace", 2]), "orchard.workspace(2)");
        compare(H.call(["focus", "title:^System Settings$"]), 'orchard.focus("title:^System Settings$")');
    }

    function test_rejects() {
        compare(H.call(["nope", "0x1"]), "");
        compare(H.call(["focus"]), "");
        compare(H.call(["focus", "0x1", 2]), "");
        compare(H.call(["focus", '0x1" }) os.execute("x']), "");
        compare(H.call(["focus", "class:firefox"]), "");
        compare(H.call(["restore", "0x1", 1.5]), "");
        compare(H.call(["restore", "0x1", "1; os.execute"]), "");
        compare(H.call(["park", "0x1", "special:x"]), "");
        compare(H.call(["quit", ""]), "");
        compare(H.call(null), "");
    }

    function test_setInput() {
        compare(H.call(["set_input", "repeat_rate", 40]), 'orchard.set_input("repeat_rate", 40)');
        compare(H.call(["set_input", "sensitivity", -0.25]), 'orchard.set_input("sensitivity", -0.25)');
        compare(H.call(["set_input", "touchpad.tap_to_click", false]), 'orchard.set_input("touchpad.tap_to_click", false)');
        compare(H.call(["set_input", "kb_layout", "de"]), "");
        compare(H.call(["set_input", "repeat_rate", "40"]), "");
        compare(H.call(["set_input", "repeat_rate", NaN]), "");
    }

    // Text arguments can't end their Lua string literal.
    function test_escaping() {
        compare(H.luaString('a"b\\c\n'), '"a\\034b\\092c\\010"');
        compare(H.call(["quit", 'x"); os.execute("id") --']),
                'orchard.quit("x\\034); os.execute(\\034id\\034) --")');
    }

    // One function, in the given order; bad calls dropped; nothing -> "".
    function test_code() {
        compare(H.code([["move", "0x1", 3], ["bad"], ["focus", "0x1"]]),
                'function() orchard.move("address:0x1", 3) orchard.focus("address:0x1") end');
        compare(H.code([]), "");
        compare(H.code([["bad"]]), "");
        compare(H.code(null), "");
    }
}
