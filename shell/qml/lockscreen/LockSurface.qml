import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import ".."
import "../lib/wallpaper.js" as W

// One screen of the lock: wallpaper, clock and notification / media stack at
// the top, status top right, and the avatar with the password field at the
// bottom of the primary screen only.
WlSessionLockSurface {
    id: root

    required property PamContext pam
    property double lockStart: 0
    property bool busy: false
    // Shown under the field: PAM's own text, or the fixed failure wording.
    property string message: ""
    property bool messageIsError: true
    property real contentOpacity: 1
    // The focused monitor, or the first screen when Hyprland does not say.
    property bool primary: {
        // qmllint disable missing-property
        const mine = root.screen ? root.screen.name : "";
        if (Hyprland.focusedMonitor)
            return Hyprland.focusedMonitor.name === mine;
        return Quickshell.screens.length > 0 && Quickshell.screens[0].name === mine;
        // qmllint enable missing-property
    }
    readonly property alias groups: notifications.groups

    signal submitted(string text)

    // FileView.text() throws while the file is missing.
    function desktopText() {
        try {
            return desktopFile.text();
        } catch (e) {
            return "";
        }
    }

    color: Tokens.wallpaperFallback

    LockBackground {
        anchors.fill: parent
        source: "file://" + W.lockSource(W.parseDesktopState(root.desktopText()).wallpaper,
                                         Quickshell.env("ORCHARD_WALLPAPER"), Quickshell.env("HOME") + "/.local/state/orchard")
    }

    // The wallpaper chosen in System Settings (see services/DesktopState).
    FileView {
        id: desktopFile
        path: Quickshell.env("HOME") + "/.local/state/orchard/desktop.json"
        blockLoading: true
        printErrors: false
    }

    BottomScrim {
        opacity: root.contentOpacity
    }

    Item {
        anchors.fill: parent
        opacity: root.contentOpacity

        LockClock {
            id: clock
            anchors.top: parent.top
            anchors.topMargin: Tokens.lockTopMargin
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Column {
            anchors.top: clock.bottom
            anchors.topMargin: Tokens.lockStackTopGap
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Tokens.lockStackGap

            LockMedia {}

            LockNotifications {
                id: notifications
                lockStart: root.lockStart
            }
        }

        LockStatus {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: Tokens.lockStatusMargin
            anchors.rightMargin: Tokens.lockStatusMargin
        }

        Column {
            visible: root.primary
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
                busy: root.busy
                fill: Tokens.lockControlTint
                message: root.message
                messageIsError: root.messageIsError
                onSubmitted: text => root.submitted(text)
                Component.onCompleted: focusInput()

                Connections {
                    target: root.pam
                    function onCompleted(result) {
                        if (result !== PamResult.Success)
                            field.fail();
                    }
                }
            }
        }
    }
}
