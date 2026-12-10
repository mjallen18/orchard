pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import ".."
import "../lib/spotlight.js" as S

// Spotlight maths: runs qalc for expressions that look calculable and exposes
// the answer. Every query bumps a generation; a run's output is applied only
// if it is still the latest, so older runs are simply left to finish (one
// short-lived Process per run, no kill races).
Item {
    id: root

    // The answer line, "" when there is none.
    property string result: ""

    property int _gen: 0
    property string _pending: ""

    visible: false

    function query(text) {
        root._gen++;
        var c = S.classify(text);
        // qalc turns ordinary words into garbage units ("firefox" -> "0 B"),
        // so only run it on text that looks like maths.
        if (!c.maths) {
            debounce.stop();
            root.result = "";
            return;
        }
        root._pending = S.qalcInput(c.text);
        // The old answer belongs to older text; Spotlight must never show or
        // copy it against the new input (a brief gap while typing is fine).
        root.result = "";
        debounce.restart();
    }

    function _run() {
        runner.createObject(root, {
            command: ["qalc", "-t", root._pending],
            input: root._pending,
            gen: root._gen,
            started: Date.now()
        });
    }

    Timer {
        id: debounce
        interval: Tokens.spotlightDebounceMs
        onTriggered: root._run()
    }

    Component {
        id: runner

        Process {
            id: proc

            property string input: ""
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
                    // Late answers (currency lookups can hit the network) are
                    // dropped; the old answer must not linger against new text.
                    if (Date.now() - proc.started > Tokens.spotlightCalcTimeoutMs) {
                        root.result = "";
                        return;
                    }
                    var r = S.qalcResult(proc.input, col.text);
                    root.result = r === null ? "" : r;
                }
            }
            onExited: {
                proc._exited = true;
                proc._maybeDestroy();
            }
        }
    }
}
