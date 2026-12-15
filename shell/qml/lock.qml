pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "lockscreen"
import "services"

// The lock screen program: started by hypridle's lock_cmd (every lock goes
// through `loginctl lock-session`). It takes the session lock, checks the
// password with PAM and, on success, fades out and releases the lock.
ShellRoot {
    id: root

    // Read-only: the shell is the one writer of the settings.
    Preferences {
        id: preferences
        writable: false
    }

    // Light or dark and the accent, as the session's shell has them.
    ThemeSettings {
        id: theme
        prefs: preferences
        appliesToApps: false
    }
    Binding {
        target: Tokens
        property: "dark"
        value: theme.dark
    }
    Binding {
        target: Tokens
        property: "accentName"
        value: theme.accentName
    }

    // Only notifications received after this point are listed.
    readonly property double lockStart: Date.now()

    // 0..1; the surfaces' content follows it, so a success fades them out.
    property real contentOpacity: 1
    property bool authBusy: false
    property string failure: ""
    // Text typed before PAM asked for it.
    property string pendingText: ""

    // PAM stores every conversation message in pamContext.message, prompts included
    // ("Password:"), and clears it before completed is emitted. So: an error
    // message from PAM (e.g. a faillock lockout, which arrives at the start of
    // the next conversation) wins; then our fixed failure text; then PAM info
    // text, but never the prompt itself.
    readonly property bool pamError: pamContext.messageIsError && pamContext.message !== ""
    readonly property string shownMessage: {
        if (root.pamError)
            return pamContext.message;
        if (root.failure !== "")
            return root.failure;
        if (!pamContext.responseRequired && pamContext.message !== "")
            return pamContext.message;
        // "Place your finger on the reader", or why a touch did not match.
        if (root.fingerprint && fingerprintContext.active && fingerprintContext.message !== "")
            return fingerprintContext.message;
        return "";
    }
    readonly property bool shownIsError: root.pamError || root.failure !== ""

    function failWith(result) {
        root.authBusy = false;
        root.pendingText = "";
        root.failure = result === PamResult.Failed ? "Incorrect password" : "Authentication error";
    }

    // A context that cannot start (missing PAM service, ...) must not leave
    // the field busy or spin: report it and try again after a pause.
    function startPam() {
        if (pamContext.start())
            return;
        root.authBusy = false;
        root.pendingText = "";
        root.failure = "Authentication error";
        retry.restart();
    }

    function submit(text) {
        if (!pamContext.active) {
            root.failure = "Authentication error";
            retry.restart();
            return;
        }
        root.failure = "";
        root.authBusy = true;
        if (pamContext.responseRequired)
            pamContext.respond(text);
        else
            root.pendingText = text;
    }

    // A fingerprint unlocks too, in a conversation of its own: pam_fprintd
    // waits for a finger, and the password must not wait behind it. The PAM
    // service only exists where programs.orchard.lock.fingerprint is on.
    FileView {
        id: fingerprintService
        path: "/etc/pam.d/orchard-lock-fingerprint"
        printErrors: false
        blockLoading: true
    }
    readonly property bool fingerprint: {
        try {
            fingerprintService.text();
            return true;
        } catch (e) {
            return false;
        }
    }

    function startFingerprint() {
        if (root.fingerprint && !unlockFade.running && !fingerprintContext.start())
            fingerprintRetry.restart();
    }

    Timer {
        id: fingerprintRetry
        // The sensor not ready, no print enrolled, or tries used up: ask
        // again later instead of spinning.
        interval: 3000
        onTriggered: root.startFingerprint()
    }

    PamContext {
        id: fingerprintContext
        config: "orchard-lock-fingerprint"
        Component.onCompleted: root.startFingerprint()

        onCompleted: result => {
            if (result === PamResult.Success) {
                root.authBusy = false;
                root.pendingText = "";
                unlockFade.start();
                return;
            }
            fingerprintRetry.restart();
        }
        onError: fingerprintRetry.restart()
    }

    Timer {
        id: retry
        interval: 1500
        onTriggered: root.startPam()
    }

    PamContext {
        id: pamContext
        config: "orchard-lock"
        // Started now so the first password goes straight in.
        Component.onCompleted: root.startPam()

        onResponseRequiredChanged: {
            if (responseRequired && root.pendingText !== "") {
                const t = root.pendingText;
                root.pendingText = "";
                respond(t);
            }
        }

        onCompleted: result => {
            if (result === PamResult.Success) {
                root.authBusy = false;
                root.pendingText = "";
                unlockFade.start();
                return;
            }
            root.failWith(result);
            // The surfaces shake in response to the same signal. A wrong
            // password gets a fresh conversation at once; an error backs off.
            if (result === PamResult.Error)
                retry.restart();
            else
                root.startPam();
        }

        onError: {
            root.failWith(PamResult.Error);
            retry.restart();
        }
    }

    NumberAnimation {
        id: unlockFade
        target: root
        property: "contentOpacity"
        to: 0
        duration: Tokens.lockFadeMs
        onFinished: {
            lock.locked = false;
            Qt.quit();
        }
    }

    Process {
        id: killOthers
        // Quickshell spawns this directly (QProcess, no wrapper shell). Kills
        // every other lock.qml instance that started before us (start time =
        // /proc/<pid>/stat field 22, ties: lower pid is older). A newer
        // instance that replaced us must survive: it will kill us instead.
        // POSIX sh builtins only, so nothing depends on hypridle's PATH. NULs
        // in cmdline are dropped by `read`, so the match sees the arguments
        // joined: "quickshell-p<path>/lock.qml".
        command: ["sh", "-c", [
            "start() { read -r s < /proc/$1/stat 2>/dev/null || return 1; s=${s##*) }; set -- $s; shift 19; echo $1; }",
            "me=$1; mine=$(start $me) || exit 0",
            "for d in /proc/[0-9]*; do",
            "  p=${d#/proc/}; [ \"$p\" = \"$me\" ] && continue",
            "  { read -r c < $d/cmdline; } 2>/dev/null",
            "  case $c in *quickshell-p*lock.qml*) ;; *) continue ;; esac",
            "  t=$(start $p) || continue",
            "  if [ \"$t\" -lt \"$mine\" ] || { [ \"$t\" -eq \"$mine\" ] && [ \"$p\" -lt \"$me\" ]; }; then kill \"$p\"; fi",
            "done"
        ].join("\n"), "sh", String(Quickshell.processId)]
    }

    // An instance that never obtained the lock was ignored by the compositor
    // (a request while the previous lock was still being replaced) and an
    // older instance holds the session: leave. Hyprland confirms (`locked`)
    // any lock it granted within 5 s of the request at the latest (its own
    // fallback when clients are slow to render), so 15 s is clearly past that
    // and this can only fire when no lock was ever granted to us, never on
    // the sole lock.
    Timer {
        interval: 15000
        running: true
        onTriggered: if (!lock.secure) Qt.quit()
    }

    WlSessionLock {
        id: lock
        locked: true
        // Quickshell clears `locked` itself when the compositor ends the lock
        // or it cannot be taken. Staying alive then would leave a windowless
        // process behind. The success path sets locked=false only after its
        // fade, so the fade still runs first.
        onLockedChanged: if (!locked) Qt.quit()

        // hypridle starts a new instance for every lock request. Hyprland
        // (misc.allow_session_lock_restore) lets a new lock replace one that
        // is already held, and the old client is never told (no `finished`),
        // so it would live on with its PAM conversation. Once this instance
        // holds the lock, terminate every other lock.qml. SIGTERM destroys
        // the old WlSessionLock without unlocking, which cannot release it.
        onSecureChanged: if (secure) killOthers.running = true

        LockSurface {
            pam: pamContext
            prefs: preferences
            lockStart: root.lockStart
            busy: root.authBusy
            message: root.shownMessage
            messageIsError: root.shownIsError
            contentOpacity: root.contentOpacity
            onSubmitted: text => root.submit(text)
        }
    }
}
