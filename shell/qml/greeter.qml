pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Greetd
import "lockscreen"
import "lib/wallpaper.js" as W
import "lib/greeter.js" as G

// The login screen: run by greeter.lua inside a bare Hyprland as the greetd
// `greeter` user. Authenticates a configured user through greetd and launches the UWSM
// session; Quickshell then exits (launch(..., true)) and so does Hyprland.
// With more than one account (Machine.users) it opens on a row of them, like
// the macOS login window: pick one, then type its password, or go back.
ShellRoot {
    id: root

    readonly property var users: G.loginUsers(Machine.users, Machine.loginUser, Machine.displayName)
    readonly property bool multiUser: root.users.length > 1
    // The account being logged in; null while the user list shows.
    property var chosen: root.multiUser ? null : (root.users.length > 0 ? root.users[0] : null)
    readonly property bool picking: root.chosen === null

    // The greeter user cannot read the login user's home, so it uses the
    // configured file (Machine.wallpaper) or else fetches the picture
    // itself. Until it loads (or if the network is down) the fallback shows.
    readonly property var wallpaper: G.wallpaperSource(Machine.wallpaper)
    property url imageUrl: root.wallpaper.url
    // The greetd conversation; every decision is in lib/greeter.js.
    property var g: G.initial()

    function dispatch(ev) {
        const r = G.step(root.g, ev);
        root.g = r.state;
        for (const a of r.actions) {
            if (a.type === "create")
                Greetd.createSession(a.user);
            else if (a.type === "cancel")
                Greetd.cancelSession();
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
    // Emitted when an account is chosen, so the field takes the keyboard.
    signal chose

    function choose(u) {
        root.chosen = u;
        root.dispatch({type: "start", user: u.name});
        root.chose();
    }

    function back() {
        retry.stop();
        root.chosen = null;
        root.dispatch({type: "cancel"});
    }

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
        if (!Greetd.available)
            root.dispatch({type: "error", message: "Login service unavailable"});
        else if (root.chosen !== null)
            root.dispatch({type: "start", user: root.chosen.name});
        else if (root.users.length === 0)
            root.dispatch({type: "error", message: "No login user configured"});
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

                // The accounts, side by side; click one to log in as it.
                Row {
                    visible: root.picking
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Tokens.lockAvatarSize / 2

                    Repeater {
                        model: root.picking ? root.users : []

                        // Avatar is a Column, so the click area sits beside it.
                        Item {
                            id: account
                            required property var modelData
                            width: face.width
                            height: face.height

                            Avatar {
                                id: face
                                name: G.shownName(account.modelData)
                                source: G.faceUrl(account.modelData.name)
                                fill: Tokens.lockControlTint
                                opacity: pick.pressed ? 0.6 : 1
                            }

                            MouseArea {
                                id: pick
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.choose(account.modelData)
                            }
                        }
                    }
                }

                Avatar {
                    visible: !root.picking
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: root.chosen ? G.shownName(root.chosen) : ""
                    source: root.chosen ? G.faceUrl(root.chosen.name) : ""
                    fill: Tokens.lockControlTint
                }

                PasswordField {
                    id: field
                    visible: !root.picking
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
                        function onChose() {
                            field.clear();
                            field.focusInput();
                        }
                    }
                }

                // Back to the user list (macOS's "Other Users" arrow).
                Text {
                    visible: root.multiUser && !root.picking
                    anchors.horizontalCenter: parent.horizontalCenter
                    textFormat: Text.PlainText
                    text: "← Other Users"
                    color: Tokens.lockInk
                    opacity: backArea.pressed ? 0.6 : 0.85
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.lockNameFont

                    MouseArea {
                        id: backArea
                        anchors.fill: parent
                        anchors.margins: -Tokens.lockAvatarGap / 2
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.back()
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
