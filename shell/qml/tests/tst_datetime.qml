import QtQuick
import QtTest
import "../lib/datetime.js" as D

TestCase {
    name: "datetime"

    function test_zones() {
        verify(D.validZone("Europe/Berlin"));
        verify(D.validZone("America/Argentina/Buenos_Aires"));
        verify(D.validZone("UTC"));
        verify(D.validZone("Etc/GMT+5"));
        verify(!D.validZone("../etc/passwd"));
        verify(!D.validZone("Europe/Berlin; rm"));
        verify(!D.validZone(""));
        verify(!D.validZone("a/b/c/d"));
        compare(D.setZoneArgs("Europe/Berlin"), ["timedatectl", "set-timezone", "Europe/Berlin"]);
        compare(D.setZoneArgs("bad zone"), []);
        compare(D.setNtpArgs(true), ["timedatectl", "set-ntp", "true"]);
        compare(D.setNtpArgs(false), ["timedatectl", "set-ntp", "false"]);
    }

    function test_parseShow() {
        var s = D.parseShow("Timezone=America/Chicago\nCanNTP=yes\nNTP=yes\nNTPSynchronized=yes\n");
        compare(s, { zone: "America/Chicago", canNtp: true, ntp: true, synced: true });
        compare(D.parseShow("Timezone=UTC\nCanNTP=no\nNTP=no\nNTPSynchronized=no\n").canNtp, false);
        compare(D.parseShow("").zone, "");
    }

    function test_filter() {
        var zones = D.parseZones("Europe/Berlin\nEurope/Paris\nAmerica/New_York\nAmerica/Argentina/Buenos_Aires\nAsia/Kolkata\nbad zone\n");
        compare(zones.length, 5);
        compare(D.filterZones(zones, "", 10).length, 5);
        compare(D.filterZones(zones, "berl", 10), ["Europe/Berlin"]);
        compare(D.filterZones(zones, "new york", 10), ["America/New_York"]);
        compare(D.filterZones(zones, "America", 10).length, 2);
        compare(D.filterZones(zones, "buenos aires", 10), ["America/Argentina/Buenos_Aires"]);
        compare(D.filterZones(zones, "zzz", 10), []);
        compare(D.filterZones(zones, "", 2).length, 2);
        // The city starting with the word comes before a region matching it.
        compare(D.filterZones(["America/Argentina/Buenos_Aires", "Europe/Argentina_Town", "Asia/Ar"], "ar", 5)[0], "Asia/Ar");
        compare(D.zoneTitle("America/Argentina/Buenos_Aires"), "Buenos Aires · America/Argentina");
        compare(D.zoneTitle("UTC"), "UTC");
    }

    function test_locale() {
        compare(D.parseLocale("   System Locale: LANG=en_US.UTF-8\n       VC Keymap: (unset)"), "en_US");
        compare(D.parseLocale("System Locale: LANG=de_DE.UTF-8\n LC_TIME=en_GB.UTF-8"), "de_DE");
        compare(D.parseLocale("System Locale: n/a"), "");
        compare(D.parseLocale(""), "");
    }

    function test_clockOptions() {
        compare(D.clockOptions({}), { hour24: false, weekday: true, date: true, seconds: false });
        compare(D.clockOptions({ "clock.hour24": true, "clock.showWeekday": false, "clock.showDate": false, "clock.showSeconds": true }),
                { hour24: true, weekday: false, date: false, seconds: true });
        compare(D.clockOptions(null).weekday, true);
    }

    function test_firstDay() {
        compare(D.firstDay("auto", 1), 1);
        compare(D.firstDay("auto", 7), 7);
        compare(D.firstDay("sunday", 1), 0);
        compare(D.firstDay("monday", 0), 1);
        compare(D.firstDay("saturday", 1), 6);
        compare(D.WEEK_STARTS.length, 4);
    }

    function test_failure() {
        compare(D.failure("Failed to set time zone: Interactive authentication required."),
                "Changing this needs an administrator's approval.");
        compare(D.failure("Failed to set time zone: Access denied"), "Changing this needs an administrator's approval.");
        compare(D.failure("Failed to set time zone: Read-only file system"),
                "The time zone is set by your system configuration (time.timeZone) and can't be changed here.");
        compare(D.failure("something odd\nmore"), "something odd");
        compare(D.failure(""), "The change was refused.");
    }
}
