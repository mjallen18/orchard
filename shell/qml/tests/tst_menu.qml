import QtQuick
import QtTest
import "../lib/menu.js" as M
import "../lib/applemenu.js" as A
import "../lib/about.js" as About

TestCase {
    name: "menu"

    function test_flattenCollapsedAndExpanded() {
        var m = A.appleMenuModel("alice");
        compare(M.flatten(m, "").length, m.length);
        var rows = M.flatten(m, "System Settings");
        compare(rows.length, m.length + 3);
        compare(rows[2].expanded, true);
        compare(rows[3].depth, 1);
        compare(rows[3].item.label, "Network…");
        compare(M.toggleExpanded("", "System Settings"), "System Settings");
        compare(M.toggleExpanded("System Settings", "System Settings"), "");
    }

    function test_appleMenuItems() {
        var m = A.appleMenuModel("alice");
        compare(m.map(function (i) { return i.label; }),
                ["About This Computer", "", "System Settings", "",
                 "Sleep", "Restart…", "Shut Down…", "", "Lock Screen", "Log Out alice…"]);
        var kids = m[2].children;
        compare(kids.map(function (i) { return i.action.cmd[0]; }),
                ["nm-connection-editor", "blueman-manager", "pavucontrol"]);
        compare(m[4].action.cmd, ["systemctl", "suspend"]);
        compare(m[5].action.cmd, ["systemctl", "reboot"]);
        compare(m[6].action.cmd, ["systemctl", "poweroff"]);
        compare(m[8].action.cmd, ["loginctl", "lock-session"]);
        compare(m[9].action.cmd, ["uwsm", "stop"]);
        compare(m[0].action.about, true);
    }

    function test_confirmOnlyForDestructive() {
        var m = A.appleMenuModel("alice");
        compare(m[4].action.confirm, null);
        compare(m[8].action.confirm, null);
        compare(m[5].action.confirm.button, "Restart");
        compare(m[6].action.confirm.button, "Shut Down");
        compare(m[9].action.confirm.button, "Log Out");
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
}
