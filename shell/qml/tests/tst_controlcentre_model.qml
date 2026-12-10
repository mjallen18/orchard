import QtQuick
import QtTest
import "../lib/ccmodel.js" as M

TestCase {
    name: "ccmodel"

    function test_wifiConnected() {
        compare(M.wifiTile({enabled: true, hardwareEnabled: true, connectedName: "Home"}),
                {on: true, enabled: true, subtitle: "Home"});
    }

    function test_wifiOnNotConnected() {
        compare(M.wifiTile({enabled: true, hardwareEnabled: true, connectedName: null}),
                {on: true, enabled: true, subtitle: "Not Connected"});
    }

    function test_wifiOff() {
        compare(M.wifiTile({enabled: false, hardwareEnabled: true, connectedName: null}),
                {on: false, enabled: true, subtitle: "Off"});
    }

    function test_wifiHardwareKilled() {
        compare(M.wifiTile({enabled: true, hardwareEnabled: false, connectedName: "Home"}),
                {on: false, enabled: false, subtitle: "Unavailable"});
    }

    function test_wifiNoDevice() {
        compare(M.wifiTile(null), {on: false, enabled: false, subtitle: "Unavailable"});
    }

    function test_bluetoothUnavailable() {
        compare(M.bluetoothTile({present: false, enabled: false, connected: []}),
                {on: false, enabled: false, subtitle: "Unavailable"});
        compare(M.bluetoothTile(null), {on: false, enabled: false, subtitle: "Unavailable"});
    }

    function test_bluetoothOff() {
        compare(M.bluetoothTile({present: true, enabled: false, connected: ["x"]}),
                {on: false, enabled: true, subtitle: "Off"});
    }

    function test_bluetoothOnNone() {
        compare(M.bluetoothTile({present: true, enabled: true, connected: []}),
                {on: true, enabled: true, subtitle: "On"});
    }

    function test_bluetoothConnectedOne() {
        compare(M.bluetoothTile({present: true, enabled: true, connected: ["Keyboard"]}),
                {on: true, enabled: true, subtitle: "Keyboard"});
    }

    function test_bluetoothConnectedMany() {
        compare(M.bluetoothTile({present: true, enabled: true, connected: ["a", "b", "c"]}),
                {on: true, enabled: true, subtitle: "3 Devices"});
    }

    function test_sortNetworks() {
        var nets = [
            {name: "weak-unknown", known: false, strength: 0.2},
            {name: "strong-unknown", known: false, strength: 0.9},
            {name: "weak-known", known: true, strength: 0.3},
            {name: "strong-known", known: true, strength: 0.8}
        ];
        var names = M.sortNetworks(nets).map(function (n) { return n.name; });
        compare(names, ["strong-known", "weak-known", "strong-unknown", "weak-unknown"]);
        // Input is not mutated.
        compare(nets[0].name, "weak-unknown");
    }

    function test_sortNetworksDropsHiddenAndDuplicates() {
        var out = M.sortNetworks([
            {name: "", known: false, strength: 1},
            {name: "A", known: false, strength: 0.2},
            {name: "A", known: false, strength: 0.6}
        ]);
        compare(out.length, 1);
        compare(out[0].strength, 0.6);
    }

    function test_rebuildSkippedWhenProjectionSame() {
        var a = [{name: "A", known: true, connected: false, secured: true, strength: 0.80}];
        var b = [{name: "A", known: true, connected: false, secured: true, strength: 0.75}];
        compare(M.rowsNeedRebuild(a, b, ""), false);
    }

    function test_rebuildOnVisibleChange() {
        var a = [{name: "A", known: true, connected: false, secured: true, strength: 0.80}];
        compare(M.rowsNeedRebuild(a, [{name: "A", known: true, connected: true, secured: true, strength: 0.8}], ""), true);
        compare(M.rowsNeedRebuild(a, [{name: "A", known: true, connected: false, secured: true, strength: 0.2}], ""), true);
        compare(M.rowsNeedRebuild(a, a.concat(a), ""), true);
    }

    function test_frozenRowNeverRebuilt() {
        var a = [{name: "A", strength: 0.8}];
        var b = [{name: "B", strength: 0.9}, {name: "A", strength: 0.1}];
        compare(M.rowsNeedRebuild(a, b, "A"), false);
        compare(M.rowsNeedRebuild(a, [{name: "B", strength: 0.9}], "A"), true);
    }

    function test_splitNetworks() {
        var rows = [
            {name: "Home", known: true, connected: false},
            {name: "Office", known: true, connected: true},
            {name: "Cafe", known: false, connected: false},
            {name: "Airport", known: false, connected: false}
        ];
        var s = M.splitNetworks(rows);
        compare(s.known.map(r => r.name), ["Office", "Home"]);
        compare(s.other.map(r => r.name), ["Cafe", "Airport"]);
        // A connected open network that isn't saved still leads Known.
        s = M.splitNetworks([{name: "Open", known: false, connected: true}]);
        compare(s.known.map(r => r.name), ["Open"]);
        compare(s.other.length, 0);
        compare(M.splitNetworks([]).known.length, 0);
    }

    function test_rowStatus() {
        compare(M.rowStatus("connecting", false, false).status, "connecting");
        compare(M.rowStatus("disconnected", true, false).subtitle, "Connecting…");
        compare(M.rowStatus("connected", true, false).status, "");
        compare(M.rowStatus("disconnecting", false, false).subtitle, "Disconnecting…");
        compare(M.rowStatus("disconnected", false, true).status, "failed");
        compare(M.rowStatus("connected", false, true).status, "");
        compare(M.rowStatus("disconnected", false, false).subtitle, "");
    }

    function test_resolvePending() {
        compare(M.resolvePending(true, "connected", 100, 1500, 40000), "done");
        compare(M.resolvePending(false, "disconnected", 100, 1500, 40000), "wait");
        compare(M.resolvePending(false, "connecting", 20000, 1500, 40000), "wait");
        compare(M.resolvePending(false, "disconnected", 2000, 1500, 40000), "failed");
        compare(M.resolvePending(false, "connecting", 40000, 1500, 40000), "failed");
    }

    function test_rowKeyTracksStatus() {
        var a = [{name: "A", connected: false, status: ""}];
        compare(M.rowsNeedRebuild(a, [{name: "A", connected: false, status: "connecting"}], ""), true);
    }

    function test_outputIcon() {
        compare(M.outputIcon("alsa_output.platform-sound.HiFi__Speaker__sink", "Built-in Audio Speakers"), "output-speakers");
        compare(M.outputIcon("alsa_output.platform-sound.HiFi__Headphones__sink", "Headphones"), "output-headphones");
        compare(M.outputIcon("bluez_output.30_82_16_A6_16_6F.1", "AirPods Pro"), "output-headphones");
        compare(M.outputIcon("bluez_output.x", "Jabra Headset"), "output-headset");
        compare(M.outputIcon("alsa_output.pci.hdmi-stereo", "HDMI / DisplayPort 1 Output"), "output-display");
        compare(M.outputIcon(null, undefined), "output-speakers");
    }

    function test_outputRows() {
        var rows = M.outputRows([
            { id: 70, name: "hp", description: "Headphones" },
            { id: 69, name: "spk", description: "Built-in Audio Speakers" },
            { id: 71, name: "bt", description: "", nickname: "Onkyo" }
        ], 69);
        compare(rows.map(function (r) { return r.label; }), ["Built-in Audio Speakers", "Headphones", "Onkyo"]);
        compare(rows.map(function (r) { return r.checked; }), [true, false, false]);
        compare(rows[1].icon, "output-headphones");
        compare(M.outputRows([{ id: 1, name: "a" }], null)[0].checked, false);
        compare(M.outputRows(null, 1), []);
    }
}
