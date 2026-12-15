pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import ".."
import "../lib/printers.js" as P

// CUPS queues and jobs for System Settings > Printers. Reads with lpstat
// every printersPollMs while the pane is shown (`detailed`); nothing runs
// otherwise. Changes go through the CUPS client tools: the default printer
// is per user (lpoptions), pausing, adding and removing need a CUPS
// administrator (wheel or lpadmin), and a refusal lands in `error`.
Item {
    id: root

    visible: false

    // The pane is on screen: poll.
    property bool detailed: false

    // [{name, state, reason, device}]
    property var printers: []
    property string defaultName: ""
    // [{id, printer, user, size}]
    property var jobs: []
    // Devices from the last scan that are not queues yet (parseScan), and
    // whether a scan is running.
    property string scanText: ""
    readonly property var found: P.parseScan(root.scanText, root.printers.map(p => p.name))
    readonly property bool scanning: scan.running
    property bool scanned: false
    // Last failed command's message, "" when none.
    property string error: ""
    // A command is running (the pane greys its buttons).
    readonly property bool busy: act.running

    property bool _again: false

    function printerNamed(name) {
        for (var i = 0; i < root.printers.length; i++)
            if (root.printers[i].name === name)
                return root.printers[i];
        return null;
    }
    function jobsOf(name) {
        return root.jobs.filter(j => j.printer === name);
    }

    function refresh() {
        if (status.running || queue.running)
            root._again = true;
        else {
            status.running = true;
            queue.running = true;
        }
    }

    function _run(argv) {
        if (argv.length === 0 || act.running)
            return;
        root.error = "";
        act.command = argv;
        act.running = true;
    }

    function makeDefault(name) { root._run(P.defaultArgs(name)); }
    function setEnabled(name, on) { root._run(P.enableArgs(name, on)); }
    function remove(name) { root._run(P.removeArgs(name)); }
    function cancelJob(id) { root._run(P.cancelArgs(id)); }
    function testPage(name) { root._run(P.testPageArgs(name)); }
    function add(name, uri) { root._run(P.addArgs(name, uri)); }

    function rescan() {
        if (scan.running)
            return;
        root.scanned = false;
        root.scanText = "";
        scan.running = true;
    }

    onDetailedChanged: if (root.detailed) root.refresh()

    Process {
        id: status
        command: P.statusArgs()
        stdout: StdioCollector {
            id: statusOut
            onStreamFinished: {
                var s = P.parseStatus(statusOut.text);
                root.printers = s.printers;
                root.defaultName = s.default;
            }
        }
        onExited: root._next()
    }

    Process {
        id: queue
        command: P.jobsArgs()
        stdout: StdioCollector {
            id: queueOut
            onStreamFinished: root.jobs = P.parseJobs(queueOut.text)
        }
        onExited: root._next()
    }

    function _next() {
        if (status.running || queue.running || !root._again)
            return;
        root._again = false;
        root.refresh();
    }

    // One change at a time; lpstat runs again once it ends.
    Process {
        id: act
        stderr: StdioCollector {
            id: actErr
        }
        onExited: (code, exitStatus) => {
            if (code !== 0)
                root.error = P.failure(actErr.text);
            root.refresh();
        }
    }

    Process {
        id: scan
        command: P.scanArgs()
        stdout: StdioCollector {
            id: scanOut
            onStreamFinished: {
                root.scanText = scanOut.text;
                root.scanned = true;
            }
        }
    }

    Timer {
        interval: Tokens.printersPollMs
        repeat: true
        running: root.detailed
        onTriggered: root.refresh()
    }
}
