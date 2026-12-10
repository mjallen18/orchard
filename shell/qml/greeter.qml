pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Greetd
import "lockscreen"
import "lib/wallpaper.js" as W
import "lib/greeter.js" as G

// The login screen: run by greeter.lua inside a bare Hyprland as the greetd
// `greeter` user. Authenticates the configured user through greetd and launches the UWSM
// session; Quickshell then exits (launch(..., true)) and so does Hyprland.
ShellRoot {
    id: root

    readonly property string loginUser: Settings.loginUser

    // The greeter user cannot read the login user's home, so it uses the
    // configured file (Settings.wallpaper) or else fetches the picture
    // itself. Until it loads (or if the network is down) the fallback shows.
    readonly property var wallpaper: G.wallpaperSource(Settings.wallpaper)
    property url imageUrl: root.wallpaper.url
    // The greetd conversation; every decision is in lib/greeter.js.
    property var g: G.initial()

    function dispatch(ev) {
        const r = G.step(root.g, ev);
        root.g = r.state;
        for (const a of r.actions) {
            if (a.type === "create")
                Greetd.createSession(root.loginUser);
            else if (a.type === "respond")
                Greetd.respond(a.text);
            else if (a.type === "launch")
                // Quits Quickshell once greetd acknowledges; greeter.lua then
                // exits Hyprland, which lets greetd start the session.
                Greetd.launch(a.command, [], true);
            else if (a.type === "scheduleRetry")
                retry.restart();
            else if (a.type === "shake")
                root.failed();
        }
    }

    // Emitted on a failed login so the field shakes.
    signal failed

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            root.dispatch({type: "authMessage", message: message, error: error, responseRequired: responseRequired});
        }
        function onAuthFailure(message) {
            root.dispatch({type: "authFailure"});
        }
        function onReadyToLaunch() {
            root.dispatch({type: "ready"});
        }
        function onError(error) {
            root.dispatch({type: "error", message: error});
        }
    }

    // Never create a session inside the signal that reported the old one's
    // failure: Quickshell cancels it right after the emit.
    Timer {
        id: retry
        interval: 1500
        onTriggered: root.dispatch({type: "retry"})
    }

    Component.onCompleted: {
        if (Greetd.available)
            root.dispatch({type: "start"});
        else
            root.dispatch({type: "error", message: "Login service unavailable"});
        if (root.wallpaper.fetch)
            root.fetchWallpaper();
    }

    function fetchWallpaper() {
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || xhr.status !== 200)
                return;
            const next = W.bingImageUrl(xhr.responseText);
            if (next)
                root.imageUrl = next;
        };
        xhr.open("GET", "https://www.bing.com/HPImageArchive.aspx?format=js&idx=0&n=1");
        xhr.send();
    }

    // The network is often not up yet at boot: retry until a picture URL is
    // known, then stop.
    Timer {
        interval: 10000
        running: root.wallpaper.fetch && root.imageUrl == ""
        repeat: true
        onTriggered: root.fetchWallpaper()
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            readonly property bool primary: Quickshell.screens.length > 0 && Quickshell.screens[0].name === modelData.name

            screen: modelData
            color: Tokens.wallpaperFallback
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "orchard-greeter"
            WlrLayershell.keyboardFocus: win.primary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            LockBackground {
                anchors.fill: parent
                source: root.imageUrl
            }

            BottomScrim {}

            LockClock {
                id: clock
                anchors.top: parent.top
                anchors.topMargin: Tokens.lockTopMargin
                anchors.horizontalCenter: parent.horizontalCenter
            }

            LockStatus {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: Tokens.lockStatusMargin
                anchors.rightMargin: Tokens.lockStatusMargin
            }

            Column {
                visible: win.primary
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Tokens.lockBottomMargin
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Tokens.lockAvatarGap

                Avatar {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: Settings.displayName !== "" ? Settings.displayName : Settings.loginUser
                    fill: Tokens.lockControlTint
                }

                PasswordField {
                    id: field
                    anchors.horizontalCenter: parent.horizontalCenter
                    busy: root.g.busy
                    fill: Tokens.lockControlTint
                    message: root.g.message
                    messageIsError: root.g.isError
                    onSubmitted: text => root.dispatch({type: "submit", text: text})
                    Component.onCompleted: focusInput()

                    Connections {
                        target: root
                        function onFailed() {
                            field.fail();
                        }
                    }
                }

                Item {
                    width: 1
                    height: Tokens.lockAvatarGap
                }

                PowerButtons {
                    anchors.horizontalCenter: parent.horizontalCenter
                    fill: Tokens.lockControlTint
                }
            }
        }
    }
}
