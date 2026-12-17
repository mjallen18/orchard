pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/pinentry.js" as P

// PIN and passphrase prompts: the other end of orchard-pinentry
// (helpers/pinentry), the pinentry gpg-agent and yubikey-agent run for a
// YubiKey's PIN or a key's passphrase. It connects to this socket once per
// prompt and sends one line of JSON; the reply goes back on the same
// connection. Prompts wait in `queue`; PinPrompt shows the first.
//
// The socket is in $XDG_RUNTIME_DIR (only the user can reach it). PINs are
// never logged: they go from the field straight to the socket.
Item {
    id: root

    visible: false

    // Tests point this elsewhere; "" turns the socket off.
    property string socketPath: {
        var dir = Quickshell.env("XDG_RUNTIME_DIR") || "";
        return dir !== "" ? dir + "/orchard-pinentry.sock" : "";
    }
    property var queue: []
    readonly property var current: root.queue.length > 0 ? root.queue[0] : null
    // A prompt arrived: shell.qml closes panels that hold keyboard focus.
    signal requested

    property int _next: 0
    // id -> the Socket the prompt came on.
    property var _sockets: ({})

    // Answer the shown prompt. ok: OK pressed; value: the PIN typed;
    // notok: a confirm's third button.
    function answer(ok, value, notok) {
        var r = root.current;
        if (!r)
            return;
        var s = root._sockets[r.id];
        if (s && s.connected) {
            s.write(P.answerLine(ok, value, notok));
            s.flush();
        }
        root._forget(r.id);
    }

    function _forget(id) {
        var m = Object.assign({}, root._sockets);
        delete m[id];
        root._sockets = m;
        root.queue = P.drop(root.queue, id);
    }

    function _received(sock, line) {
        // One prompt per connection.
        if (sock.promptId !== 0)
            return;
        var r = P.parse(line);
        if (!r) {
            sock.connected = false;
            return;
        }
        r.id = ++root._next;
        sock.promptId = r.id;
        var m = Object.assign({}, root._sockets);
        m[r.id] = sock;
        root._sockets = m;
        root.queue = P.enqueue(root.queue, r);
        root.requested();
    }

    // Listen a moment after loading: on a config reload the old generation's
    // server deletes the socket file as it goes, which would otherwise take
    // the new one's socket with it.
    property bool _armed: false
    Timer {
        interval: 1000
        running: true
        onTriggered: root._armed = true
    }

    SocketServer {
        active: root._armed && root.socketPath !== ""
        path: root.socketPath
        handler: Socket {
            id: sock
            property int promptId: 0
            parser: SplitParser {
                onRead: line => root._received(sock, line)
            }
            // gpg-agent gave up (timeout, the client was interrupted).
            onConnectionStateChanged: {
                if (!sock.connected && sock.promptId !== 0)
                    root._forget(sock.promptId);
            }
        }
    }
}
