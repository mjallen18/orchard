import QtQuick
import QtTest
import "../lib/prefs.js" as P
import "../lib/hypr.js" as H

TestCase {
    name: "Prefs"

    function defaults(values) {
        return P.defaultsOf([{ values: values || {}, locked: [] }]);
    }

    function test_schemaDefaultsWithoutFiles() {
        var d = P.defaultsOf([]);
        compare(d["dock.iconSize"], 48);
        compare(d["dock.magnify"], false);
        compare(d["wallpaper"], "");
        compare(P.keys().length, Object.keys(P.SCHEMA).length);
        // A copy: editing it leaves the schema alone.
        d["dock.pins"].push("x");
        verify(P.SCHEMA["dock.pins"].default.indexOf("x") < 0);
    }

    function test_validate() {
        compare(P.validate("dock.magnify", true), true);
        compare(P.validate("dock.magnify", "yes"), undefined);
        compare(P.validate("dock.iconSize", 200), 80);
        compare(P.validate("dock.iconSize", 50.4), 50);
        compare(P.validate("dock.iconSize", NaN), undefined);
        compare(P.validate("dock.pins", ["a", "", "a", "b"]), ["a", "b"]);
        compare(P.validate("dock.pins", ["a", 3]), undefined);
        compare(P.validate("wallpaper", "bing"), "bing");
        compare(P.validate("wallpaper", "/x.jpg"), "/x.jpg");
        compare(P.validate("wallpaper", "x.jpg"), undefined);
        compare(P.validate("no.such.key", true), undefined);
    }

    function test_defaultLayers() {
        var user = P.parseDefaults(JSON.stringify({ version: 1, values: { "dock.magnify": true } }));
        var system = P.parseDefaults(JSON.stringify({ values: { "dock.magnify": false, "dock.iconSize": 64, "bogus": 1,
                                                                "dock.autohide": "no" } }));
        var d = P.defaultsOf([user, system]);
        compare(d["dock.magnify"], true);
        compare(d["dock.iconSize"], 64);
        compare(d["dock.autohide"], false);
        compare(P.parseDefaults("not json").values, {});
        compare(P.parseDefaults(JSON.stringify({ locked: ["dock.*", 3, ""] })).locked, ["dock.*"]);
    }

    function test_resolveOrder() {
        var d = defaults({ "dock.iconSize": 64 });
        var o = P.set({}, d, "dock.magnify", true);
        var r = P.resolve(d, o);
        compare(r.values["dock.magnify"], true);
        compare(r.values["dock.iconSize"], 64);
        compare(r.dropped, []);
    }

    function test_staleOverrideDropped() {
        var before = defaults({ "dock.iconSize": 48 });
        var o = P.set({}, before, "dock.iconSize", 70);
        compare(o["dock.iconSize"], { value: 70, over: 48 });
        // The Nix value changed: it wins over the older override.
        var after = defaults({ "dock.iconSize": 56 });
        var r = P.resolve(after, o);
        compare(r.values["dock.iconSize"], 56);
        compare(r.dropped, ["dock.iconSize"]);
        compare(r.overrides, {});
        // Unchanged default: the override stays.
        compare(P.resolve(before, o).values["dock.iconSize"], 70);
    }

    function test_overrideEqualToDefaultDropped() {
        // Export + rebuild: the new default equals the override's value.
        var o = { "dock.magnify": { value: true, over: false } };
        var r = P.resolve(defaults({ "dock.magnify": true }), o);
        compare(r.values["dock.magnify"], true);
        compare(r.dropped, ["dock.magnify"]);
    }

    function test_unknownKeyDropped() {
        var r = P.resolve(defaults(), { "gone.key": { value: 1, over: 0 } });
        compare(r.dropped, ["gone.key"]);
    }

    function test_setAndReset() {
        var d = defaults();
        compare(P.set({}, d, "dock.magnify", "yes"), null);
        var o = P.set({}, d, "dock.magnify", true);
        o = P.set(o, d, "dock.autohide", true);
        compare(Object.keys(o).sort(), ["dock.autohide", "dock.magnify"]);
        // Back to the default: no override left.
        compare(Object.keys(P.set(o, d, "dock.magnify", false)), ["dock.autohide"]);
        compare(Object.keys(P.reset(o, "dock.autohide")), ["dock.magnify"]);
    }

    function test_overridesRoundTrip() {
        var d = defaults();
        var o = P.set({}, d, "dock.pins", ["firefox"]);
        o = P.set(o, d, "wallpaper", "/w.jpg");
        var back = P.parseOverrides(P.serializeOverrides(o));
        compare(back, o);
        compare(P.parseOverrides(JSON.stringify({ values: { "dock.magnify": { value: "x", over: false },
                                                            "dock.autohide": { value: true } } })), {});
    }

    function test_locked() {
        verify(P.isLocked(["dock.*"], "dock.magnify"));
        verify(P.isLocked(["wallpaper"], "wallpaper"));
        verify(!P.isLocked(["dock.*"], "dockx.magnify"));
        verify(!P.isLocked([], "dock.magnify"));
    }

    function test_migrate() {
        var d = defaults();
        var desk = JSON.stringify({ wallpaper: "bing", autoBrightness: true, brightnessOffset: 0.2,
                                    autoKeyboard: false, keyboardLevel: 0.4 });
        var dock = JSON.stringify({ pins: ["firefox"], magnify: false, autohide: true, iconSize: 48 });
        var o = P.migrate(desk, dock, d);
        // Values equal to the defaults are not overrides.
        compare(Object.keys(o).sort(), ["display.autoBrightness", "dock.autohide", "dock.pins", "wallpaper"]);
        compare(o["dock.pins"], { value: ["firefox"], over: d["dock.pins"] });
        compare(P.migrate("", "", d), {});
        compare(P.migrate("garbage", "{", d), {});
    }

    function test_exportNix() {
        var d = defaults({ "wallpaper": "/nix/store/a.jpg" });
        var o = P.set({}, d, "dock.magnify", true);
        o = P.set(o, d, "dock.pins", ["firefox", "foot"]);
        o = P.set(o, d, "wallpaper", "bing");
        compare(P.exportNix(o),
                "programs.orchard = {\n"
                + "  dock.magnify = true;\n"
                + "  dock.pins = [ \"firefox\" \"foot\" ];\n"
                + "  wallpaper = null;\n"
                + "};\n");
        compare(P.exportNix(P.set({}, d, "wallpaper", "/home/a/${x}.jpg")),
                "programs.orchard = {\n  wallpaper = \"/home/a/\\${x}.jpg\";\n};\n");
        compare(P.exportNix({}), "");
    }

    function test_numberType() {
        compare(P.validate("pointer.speed", 0.333), 0.33);
        compare(P.validate("pointer.speed", -4), -1);
        compare(P.validate("pointer.speed", "fast"), undefined);
        compare(P.validate("keyboard.repeatDelay", 100), 150);
    }

    function test_compositorCalls() {
        var v = P.defaultsOf([]);
        var all = P.compositorCalls(v);
        compare(all.length, 6);
        verify(all.every(function (c) { return c[0] === "set_input"; }));
        compare(P.compositorCalls(v, "keyboard.repeatRate"), [["set_input", "repeat_rate", 25]]);
        compare(P.compositorCalls(v, "dock.magnify"), []);
        // Every compositor key names an option orchard.set_input accepts.
        Object.keys(P.SCHEMA).forEach(function (k) {
            if (P.SCHEMA[k].route === "compositor")
                verify(H.INPUT_OPTIONS.indexOf(P.SCHEMA[k].hypr) >= 0, k);
        });
    }

    function test_enumAndFont() {
        compare(P.validate("appearance.mode", "light"), "light");
        compare(P.validate("appearance.mode", "sepia"), undefined);
        compare(P.validate("appearance.mode", "auto"), "auto");
        compare(P.validate("appearance.auto.light", "06:30"), "06:30");
        compare(P.validate("appearance.auto.light", "6:30"), undefined);
        compare(P.validate("appearance.auto.dark", "24:00"), undefined);
        compare(P.validate("appearance.accent", "graphite"), "graphite");
        compare(P.validate("appearance.fonts.sans", "SF Pro Display"), "SF Pro Display");
        compare(P.validate("appearance.fonts.sans", "a'b"), undefined);
        compare(P.validate("appearance.fonts.sans", "a,b"), undefined);
        compare(P.validate("appearance.fonts.sans", "a\nb"), undefined);
        compare(P.validate("appearance.fonts.sans", " Inter"), undefined);
        compare(P.validate("appearance.fonts.sans", ""), undefined);
        compare(P.exportNix(P.set({}, P.defaultsOf([]), "appearance.mode", "light")),
                "programs.orchard = {\n  appearance.mode = \"light\";\n};\n");
    }

    function test_themeArgs() {
        var v = P.defaultsOf([]);
        compare(P.themeArgs(v, true), ["dark", "black", "24", "Inter", "JetBrainsMono NFM", "11", "left", "blue"]);
        // Auto passes what it currently is.
        v["appearance.mode"] = "auto";
        compare(P.themeArgs(v, false)[0], "light");
        // THEME_ARGS is exactly the theme-route keys.
        var theme = Object.keys(P.SCHEMA).filter(function (k) { return P.SCHEMA[k].route === "theme"; });
        compare(P.THEME_ARGS.slice().sort(), theme.sort());
    }

    function test_lockedIgnoresOverride() {
        var d = defaults();
        var o = { "dock.magnify": { value: true, over: false }, "idle.lockAfter": { value: 60, over: 300 } };
        var r = P.resolve(d, o, ["dock.*"]);
        compare(r.values["dock.magnify"], false);
        compare(r.values["idle.lockAfter"], 60);
        compare(r.dropped, ["dock.magnify"]);
        compare(Object.keys(r.overrides), ["idle.lockAfter"]);
        // Unlocked again: the (now dropped) override is gone, not revived.
        compare(P.resolve(d, r.overrides, []).values["dock.magnify"], false);
    }

    function test_serviceCalls() {
        var v = P.defaultsOf([]);
        compare(P.serviceCalls(v), [["idle", "270", "300", "305"], ["nightshift", "4000", "-", "-"]]);
        v["nightShift.schedule"] = true;
        v["idle.lockAfter"] = 0;
        compare(P.serviceCalls(v, "nightShift.from"), [["nightshift", "4000", "22:00", "07:00"]]);
        compare(P.serviceCalls(v, "idle.lockAfter"), [["idle", "270", "0", "305"]]);
        compare(P.serviceCalls(v, "dock.magnify"), []);
        compare(P.validate("idle.dimAfter", -5), 0);
        compare(P.validate("nightShift.temperature", 9000), 6500);
    }

    function test_exportServiceKeys() {
        var d = P.defaultsOf([]);
        var o = P.set({}, d, "idle.lockAfter", 0);
        o = P.set(o, d, "idle.dimAfter", 120);
        compare(P.exportNix(o), "programs.orchard = {\n  idle.dimAfter = 120;\n  idle.lockAfter = null;\n};\n");
        // The schedule is one nullable attrset: on with its times, or null.
        var s = P.set({}, d, "nightShift.schedule", true);
        compare(P.exportNix(s, P.resolve(d, s).values),
                "programs.orchard = {\n  nightShift.schedule = { from = \"22:00\"; to = \"07:00\"; };\n};\n");
        var t = P.set({}, d, "nightShift.to", "06:30");
        compare(P.exportNix(t, P.resolve(d, t).values), "programs.orchard = {\n  nightShift.schedule = null;\n};\n");
    }

    function test_notificationKeys() {
        var d = P.defaultsOf([]);
        compare(d["notifications.banners"], true);
        compare(d["notifications.bannerSeconds"], 5);
        compare(d["notifications.muted"].length, 0);
        compare(P.validate("notifications.bannerSeconds", 1), 2); // clamped
        compare(P.validate("notifications.bannerSeconds", 30), 30);
        compare(P.validate("notifications.muted", ["firefox", "firefox"]).length, 1); // de-duplicated
        compare(P.validate("notifications.muted", [1]), undefined);
        // Focus's schedule exports like Night Shift's, as one nullable attrset.
        var f = P.set({}, d, "focus.schedule", true);
        f = P.set(f, d, "focus.from", "21:30");
        compare(P.exportNix(f, P.resolve(d, f).values),
                "programs.orchard = {\n  focus.schedule = { from = \"21:30\"; to = \"07:00\"; };\n};\n");
        var m = P.set({}, d, "notifications.muted", ["firefox"]);
        compare(P.exportNix(m, P.resolve(d, m).values),
                "programs.orchard = {\n  notifications.muted = [ \"firefox\" ];\n};\n");
    }
}
