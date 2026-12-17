pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Polkit
import ".."

// The session's polkit agent: administrator password requests from apps
// (the App Store installing, GNOME Disks, run0). Quickshell's PolkitAgent
// registers with polkitd; `flow` is the request being shown, which
// AdminPrompt draws. Only one agent per session can register, so this only
// runs where the NixOS module set `Machine.polkitAgent` (it then no longer
// starts hyprpolkitagent).
//
// Registration is retried: on a config reload the old generation still
// holds the registration for a moment, and after a rebuild a running
// hyprpolkitagent holds it until it exits (at the next login).
Item {
    id: root

    visible: false

    // Off in the source tree, so test runs never register with polkitd.
    property bool wanted: Machine.polkitAgent
    readonly property PolkitAgent agent: loader.item as PolkitAgent
    readonly property bool registered: root.agent ? root.agent.isRegistered : false
    // The active AuthFlow, or null.
    readonly property var flow: root.agent ? root.agent.flow : null
    // A request arrived: shell.qml closes panels that hold the keyboard.
    signal requested

    property bool _armed: false
    property int _tries: 0

    Timer {
        interval: 1000
        running: root.wanted
        onTriggered: root._armed = true
    }

    Loader {
        id: loader
        active: root.wanted && root._armed
        sourceComponent: PolkitAgent {
            onAuthenticationRequestStarted: root.requested()
        }
    }

    // Not registered a while after starting: drop the agent and make a new
    // one, backing off to a minute between tries.
    Timer {
        interval: Math.min(60000, 3000 * Math.pow(2, Math.min(root._tries, 5)))
        running: loader.active && !root.registered
        onTriggered: {
            if (root._tries === 0)
                console.warn("polkit agent not registered yet (is another agent running?); retrying");
            root._tries++;
            loader.active = false;
            loader.active = Qt.binding(() => root.wanted && root._armed);
        }
    }

    onRegisteredChanged: if (root.registered) root._tries = 0
}
