pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import ".."
import "../lib/vpn.js" as V

// Nebula VPN state, shared by System Settings > VPN, the Control Centre and
// the menu bar. One `systemctl show` covers every network.
//
// Polling runs only while a view lists the networks (`detailed`: the Control
// Centre is open or the VPN pane is shown). The rest of the time the bar's
// indicator follows `ip -o monitor link`: nebula's tun device appears when a
// network comes up and goes away when it stops, so a link event for one of
// those devices triggers a single status read. Nothing runs at all when no
// networks are configured.
Item {
    id: root

    visible: false

    readonly property var networks: Settings.nebulaNetworks.filter(n => n && V.validName(n.name))
    readonly property var names: root.networks.map(n => n.name)
    readonly property bool present: root.networks.length > 0
    // A view lists the networks: status every vpnPollMs, and addresses.
    property bool detailed: false

    // name -> {state, since} from the last poll.
    property var polled: ({})
    // name -> "10.1.1.8/24" (connected networks with a known device).
    property var addrs: ({})
    // name -> "start" | "stop" while systemctl runs, so switches move at once.
    property var pending: ({})

    readonly property var connectedNames: V.connected(root.names, root.polled)
    readonly property bool anyConnected: root.connectedNames.length > 0

    property bool _again: false

    function stateOf(name) {
        var p = root.polled[name];
        return V.shownState(p ? p.state : "", root.pending[name] || "");
    }
    function sinceOf(name) {
        var p = root.polled[name];
        return p ? p.since : "";
    }
    function addrOf(name) {
        return root.addrs[name] || "";
    }
    function deviceOf(name) {
        var i = root.names.indexOf(name);
        return i >= 0 ? String(root.networks[i].device || "") : "";
    }
    function busy(name) {
        return !!root.pending[name];
    }

    function refresh() {
        if (!root.present)
            return;
        if (status.running)
            root._again = true;
        else
            status.running = true;
    }

    // Start (on) or stop a network; the polkit rule from
    // programs.orchard.vpn.nebula.withoutPassword makes this passwordless.
    function toggle(name, on) {
        var i = root.names.indexOf(name);
        var proc = i >= 0 ? toggles.objectAt(i) as Process : null;
        if (!proc || proc.running)
            return;
        var p = Object.assign({}, root.pending);
        p[name] = on ? "start" : "stop";
        root.pending = p;
        proc.command = V.toggleArgs(name, on);
        proc.running = true;
    }

    function _setPolled(name, value) {
        var m = Object.assign({}, root.polled);
        m[name] = value;
        root.polled = m;
    }

    onDetailedChanged: if (root.detailed) root.refresh()
    Component.onCompleted: {
        if (root.present) {
            root.refresh();
            monitor.running = true;
        }
    }

    Process {
        id: status
        command: V.statusArgsAll(root.names)
        stdout: StdioCollector {
            id: statusOut
            onStreamFinished: {
                root.polled = V.parseShowAll(statusOut.text);
                if (root.detailed && root.anyConnected && !addr.running)
                    addr.running = true;
                else if (!root.anyConnected)
                    root.addrs = {};
            }
        }
        onExited: if (root._again) {
            root._again = false;
            status.running = true;
        }
    }

    Process {
        id: addr
        command: V.addrAllArgs()
        stdout: StdioCollector {
            id: addrOut
            onStreamFinished: {
                var m = {};
                root.connectedNames.forEach(n => {
                    var a = V.addrFor(addrOut.text, root.deviceOf(n));
                    if (a)
                        m[n] = a;
                });
                root.addrs = m;
            }
        }
    }

    Instantiator {
        id: toggles
        model: root.names
        delegate: Process {
            id: toggler
            required property string modelData
            onExited: (code, exitStatus) => {
                if (code !== 0)
                    root._setPolled(toggler.modelData, { state: "failed", since: "" });
                var p = Object.assign({}, root.pending);
                delete p[toggler.modelData];
                root.pending = p;
                root.refresh();
            }
        }
    }

    Timer {
        interval: Tokens.vpnPollMs
        repeat: true
        running: root.present && root.detailed
        onTriggered: root.refresh()
    }

    // Link events, between polls (see the header).
    Process {
        id: monitor
        command: ["ip", "-o", "monitor", "link"]
        stdout: SplitParser {
            onRead: line => {
                if (V.linkEvent(line, root.networks.map(n => String(n.device || ""))))
                    debounce.restart();
            }
        }
        // ip should not exit; if it does, start it again a little later.
        onExited: respawn.start()
    }
    Timer {
        id: debounce
        interval: Tokens.vpnLinkDebounceMs
        onTriggered: root.refresh()
    }
    Timer {
        id: respawn
        interval: Tokens.vpnMonitorRespawnMs
        onTriggered: {
            root.refresh();
            monitor.running = true;
        }
    }
}
