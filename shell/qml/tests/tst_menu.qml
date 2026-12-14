import QtQuick
import QtTest
import "../lib/menu.js" as M
import "../lib/applemenu.js" as A
import "../lib/about.js" as About

TestCase {
    name: "menu"

    function test_flattenCollapsedAndExpanded() {
        var m = [
            { label: "A", separator: false, action: null },
            { label: "Sub", separator: false, action: null,
              children: [{ label: "One", separator: false, action: null }, { label: "Two", separator: false, action: null }] }
        ];
        compare(M.flatten(m, "").length, m.length);
        var rows = M.flatten(m, "Sub");
        compare(rows.length, m.length + 2);
        compare(rows[1].expanded, true);
        compare(rows[2].depth, 1);
        compare(rows[2].item.label, "One");
        compare(M.toggleExpanded("", "Sub"), "Sub");
        compare(M.toggleExpanded("Sub", "Sub"), "");
    }

    function item(m, label) {
        return m.filter(function (i) { return i.label === label; })[0].action;
    }

    function test_appleMenuItems() {
        var m = A.appleMenuModel("alice");
        compare(m.map(function (i) { return i.label; }),
                ["About This Computer", "", "System Settings…", "", "Force Quit…", "",
                 "Sleep", "Restart…", "Shut Down…", "", "Lock Screen", "Log Out alice…"]);
        compare(item(m, "System Settings…").cmd, ["qs", "ipc", "call", "settings", "open", "last"]);
        compare(item(m, "Force Quit…").cmd, ["qs", "ipc", "call", "forcequit", "open"]);
        compare(item(m, "Sleep").cmd, ["systemctl", "suspend"]);
        compare(item(m, "Restart…").cmd, ["systemctl", "reboot"]);
        compare(item(m, "Shut Down…").cmd, ["systemctl", "poweroff"]);
        compare(item(m, "Lock Screen").cmd, ["loginctl", "lock-session"]);
        compare(item(m, "Log Out alice…").cmd, ["uwsm", "stop"]);
        compare(item(m, "About This Computer").about, true);
    }

    function test_confirmOnlyForDestructive() {
        var m = A.appleMenuModel("alice");
        compare(item(m, "Sleep").confirm, null);
        compare(item(m, "Lock Screen").confirm, null);
        // Force Quit confirms inside its own sheet.
        compare(item(m, "Force Quit…").confirm, null);
        compare(item(m, "Restart…").confirm.button, "Restart");
        compare(item(m, "Shut Down…").confirm.button, "Shut Down");
        compare(item(m, "Log Out alice…").confirm.button, "Log Out");
    }

    function test_aboutParsing() {
        compare(About.cleanModel("Apple MacBook Pro (14-inch, 2021)\u0000"), "Apple MacBook Pro (14-inch, 2021)");
        compare(About.cleanModel(""), "—");
        compare(About.cleanModel(undefined), "—");
        compare(About.osVersion('NAME=NixOS\nVERSION="25.11 (Xantusia)"\nID=nixos\n'), "25.11 (Xantusia)");
        compare(About.osVersion("NAME=NixOS\n"), "—");
        compare(About.osVersion(""), "—");
        compare(About.memTotal("MemTotal:       16384000 kB\nMemFree: 1 kB\n"), "16 GB");
        compare(About.memTotal("MemTotal:       32768000 kB\n"), "31 GB");
        compare(About.memTotal("nothing"), "—");
        compare(About.orDash("  "), "—");
    }

    function test_aboutSplitModel() {
        compare(About.splitModel("Apple MacBook Pro (16-inch, M2 Pro, 2023)\u0000"),
                { name: "MacBook Pro", detail: "16-inch, M2 Pro, 2023" });
        compare(About.splitModel("Raspberry Pi 4 Model B Rev 1.4"),
                { name: "Raspberry Pi 4 Model B Rev 1.4", detail: "" });
        compare(About.splitModel(""), { name: "—", detail: "" });
        compare(About.splitModel("Apple (M1)"), { name: "Apple", detail: "M1" });
    }

    function test_trayClick() {
        // Left and right open the menu whenever there is one.
        compare(M.trayClick("left", true), "menu");
        compare(M.trayClick("right", true), "menu");
        compare(M.trayClick("left", false), "activate");
        compare(M.trayClick("right", false), "activate");
        compare(M.trayClick("middle", true), "secondary");
        compare(M.trayClick("middle", false), "secondary");
    }

    function test_trayLabel() {
        compare(M.trayLabel("_Preferences"), "Preferences");
        compare(M.trayLabel("snake__case"), "snake_case");
        compare(M.trayLabel("Show App"), "Show App");
        compare(M.trayLabel(undefined), "");
    }

    function test_trayModel() {
        var ref = {};
        var m = M.trayModel([
            { text: "_Quit", enabled: true, isSeparator: false, buttonType: 0, checkState: 0, children: [], ref: ref },
            { text: "", enabled: true, isSeparator: true, buttonType: 0, checkState: 0, children: [] },
            { text: "5-hour limit: 64%", enabled: false, isSeparator: false, buttonType: 0, checkState: 0, children: [] },
            { text: "Enable", enabled: true, isSeparator: false, buttonType: 1, checkState: 2, children: [] },
            { text: "For…", enabled: true, isSeparator: false, buttonType: 0, checkState: 0,
              children: [{ text: "1 hour", enabled: true, isSeparator: false, buttonType: 2, checkState: 0, children: [] }] }
        ]);
        compare(m[0].label, "Quit");
        verify(m[0].action.entry === ref);
        compare(m[0].disabled, undefined);
        compare(m[0].checked, undefined);
        verify(m[1].separator);
        compare(m[2].disabled, true);
        compare(m[3].checked, true);
        compare(m[4].children.length, 1);
        compare(m[4].children[0].checked, false);
        verify(M.hasCheckable(m));
        verify(M.hasCheckable([{ label: "x", children: [{ label: "y", checked: false }] }]));
        verify(!M.hasCheckable(M.trayModel([{ text: "a", enabled: true, buttonType: 0, children: [] }])));
        // The flattened rows expand the submenu inline like the Apple menu.
        compare(M.flatten(m, "For…").length, 6);
    }

    function test_reopenAllowed() {
        verify(M.reopenAllowed(0, 1000, 300));
        verify(!M.reopenAllowed(1000, 1100, 300));
        verify(M.reopenAllowed(1000, 1300, 300));
    }
}
