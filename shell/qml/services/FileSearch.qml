pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import ".."
import "../lib/spotlight.js" as S

// Spotlight files: `localsearch search` (Tracker's index) for the query.
// Same generation scheme as Calculator: one Process per run, stale or
// late answers are ignored, nothing is ever killed.
Item {
    id: root

    // [{path, name, folder}], at most Tokens.spotlightMaxFiles.
    property var files: []

    property int _gen: 0
    property string _pending: ""

    visible: false

    function query(text) {
        root._gen++;
        var t = String(text === undefined || text === null ? "" : text).trim();
        if (t.length < 2) {
            debounce.stop();
            root.files = [];
            return;
        }
        root._pending = t;
        debounce.restart();
    }

    function _run() {
        var t = root._pending;
        var cmd = ["localsearch", "search", "-l", String(Tokens.spotlightMaxFiles * 2)];
        // A leading dash must not be parsed as an option.
        if (t.charAt(0) === "-")
            cmd.push("--");
        cmd.push(t);
        runner.createObject(root, {
            command: cmd,
            gen: root._gen,
            started: Date.now()
        });
    }

    Timer {
        id: debounce
        interval: Tokens.spotlightFileDebounceMs
        onTriggered: root._run()
    }

    Component {
        id: runner

        Process {
            id: proc

            property int gen: 0
            property double started: 0
            // Destroyed only once both have happened, else the answer is lost.
            property bool _exited: false
            property bool _finished: false

            function _maybeDestroy() {
                if (_exited && _finished)
                    Qt.callLater(proc.destroy);
            }

            running: true
            stdout: StdioCollector {
                id: col
                onStreamFinished: {
                    proc._finished = true;
                    proc._maybeDestroy();
                    if (!S.acceptAnswer(proc.gen, root._gen))
                        return;
                    if (Date.now() - proc.started > Tokens.spotlightFileTimeoutMs) {
                        root.files = [];
                        return;
                    }
                    root.files = S.parseFiles(col.text, Tokens.spotlightMaxFiles);
                }
            }
            onExited: {
                proc._exited = true;
                proc._maybeDestroy();
            }
        }
    }
}
