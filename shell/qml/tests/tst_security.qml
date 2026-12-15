import QtQuick
import QtTest
import "../lib/security.js" as S

TestCase {
    name: "security"

    function test_names() {
        verify(S.validName("org.mozilla.firefox"));
        verify(S.validName("devices"));
        verify(!S.validName("a b"));
        verify(!S.validName("a;b"));
        verify(!S.validName(""));
        compare(S.removeArgs("devices", "camera", "org.app.Cam").slice(-5),
                ["DeletePermission", "sss", "devices", "camera", "org.app.Cam"]);
        compare(S.removeArgs("devices", "camera", "bad app"), []);
        compare(S.removeArgs("devices", "../x", "a"), []);
        compare(S.permissionsArgs()[0], "sh");
        verify(S.permissionsArgs()[2].indexOf("devices:camera") >= 0);
        verify(S.permissionsArgs()[2].indexOf("background:background") >= 0);
    }

    function test_parsePermissions() {
        var text = "## devices camera\n"
            + "{\"type\":\"a{sas}v\",\"data\":[{\"org.app.Cam\":[\"yes\"],\"org.other\":[\"no\"],\"bad app\":[\"yes\"]},{\"type\":\"s\",\"data\":\"\"}]}\n\n"
            + "## devices microphone\n\n"
            + "## location location\n"
            + "{\"type\":\"a{sas}v\",\"data\":[{\"org.maps\":[\"ask\"]},{\"type\":\"s\",\"data\":\"\"}]}\n\n"
            + "## screenshot screenshot\nnot json\n\n";
        var r = S.parsePermissions(text);
        compare(r.length, 6);
        compare(r[0].label, "Camera");
        compare(r[0].apps, [{ app: "org.app.Cam", grant: "yes" }, { app: "org.other", grant: "no" }]);
        compare(r[1].apps, []);
        compare(r[3].table, "location");
        compare(r[3].apps, [{ app: "org.maps", grant: "ask" }]);
        compare(r[4].apps, []);
        compare(S.parsePermissions("").length, 6);
        compare(S.parsePermissions("").every(c => c.apps.length === 0), true);
        compare(S.grantLabel("yes"), "Allowed");
        compare(S.grantLabel("no"), "Not allowed");
        compare(S.grantLabel("ask"), "Asks each time");
        compare(S.grantLabel(""), "Set");
    }

    function test_inUse() {
        compare(S.inUse(null), "Not in use");
        compare(S.inUse(["Firefox", "Zoom"]), "In use by Firefox, Zoom");
        compare(S.inUse([]), "In use");
    }

    function test_encryption() {
        var names = S.parseEncryption("nvme0n1 disk\nnvme0n1p6 part\ncryptroot crypt\nzram0 disk\n");
        compare(names, ["cryptroot"]);
        compare(S.parseEncryption("sda disk\nsda1 part\n"), []);
        compare(S.parseEncryption(""), []);
        compare(S.encryptionLabel(["cryptroot"]), "On · cryptroot");
        compare(S.encryptionLabel([]), "Off");
    }

    function test_firewall() {
        compare(S.parseFirewall("LoadState=loaded\nActiveState=active\n"), "active");
        compare(S.parseFirewall("LoadState=loaded\nActiveState=inactive\n"), "inactive");
        compare(S.parseFirewall("LoadState=not-found\nActiveState=inactive\n"), "none");
        compare(S.parseFirewall(""), "none");
        compare(S.firewallLabel("active"), "On");
        compare(S.firewallLabel("inactive"), "Off");
        compare(S.firewallLabel("none"), "Not configured");
    }

    function test_fingerprint() {
        compare(S.fingerprintArgs("matt"), ["fprintd-list", "matt"]);
        compare(S.fingerprintArgs("a b"), []);
        compare(S.fingerprintArgs(""), []);
        var t = "found 1 devices\nDevice at /net/x\nUsing device /net/x\nFingerprints for user matt on Sensor (press):\n - #0: right-index-finger\n - #1: left-thumb\n";
        var fp = S.parseFingerprints(t);
        compare(fp.sensor, true);
        compare(fp.fingers, ["right-index-finger", "left-thumb"]);
        compare(S.fingerprintLabel(fp), "2 fingerprints");
        compare(S.fingerprintLabel({ sensor: true, fingers: ["right-index-finger"] }), "Right index finger");
        compare(S.fingerprintLabel({ sensor: true, fingers: [] }), "No fingerprints enrolled");
        compare(S.fingerprintLabel(S.parseFingerprints("")), "No fingerprint sensor");
        compare(S.parseFingerprints("found 1 devices\nNo fingerprints enrolled\n").sensor, true);
        compare(S.fingerName("left-thumb"), "Left thumb");
    }

    function test_lock() {
        compare(S.lockLabel(0), "Never");
        compare(S.lockLabel(300), "After 5 minutes of inactivity");
        compare(S.lockLabel(60), "After 1 minute of inactivity");
        compare(S.lockLabel(30), "After 30 seconds of inactivity");
    }
}
