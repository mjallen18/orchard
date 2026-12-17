pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../bar"
import "../lib/polkit.js" as A

// The administrator password sheet ("<app> wants to make changes"): the
// polkit request in `flow` (a Quickshell AuthFlow, from AdminAuth). A
// centred overlay sheet like the PIN dialog, with exclusive keyboard focus:
// Return submits, Escape cancels.
//
// polkit runs the polkit-1 PAM stack as one conversation, so a stack that
// tries Touch ID / a security key (pam_u2f) or a fingerprint first shows
// that as a waiting line; the password field takes input once PAM asks for
// it. The password goes from the field to `flow.submit` and is cleared.
PanelWindow {
    id: root

    // An AuthFlow (or a stand-in with the same members, for tests).
    property var flow: null
    readonly property bool open: root.flow !== null && !root.flow.isCompleted
    readonly property bool asking: root.open && root.flow.isResponseRequired
    // Wrong passwords for this request.
    property int failures: 0

    function accept() {
        if (!root.asking)
            return;
        var value = field.text;
        field.text = "";
        root.flow.submit(value);
    }

    function cancel() {
        field.text = "";
        if (root.open)
            root.flow.cancelAuthenticationRequest();
    }

    function switchIdentity() {
        if (!root.open || root.flow.identities.length < 2)
            return;
        field.text = "";
        root.failures = 0;
        root.flow.selectedIdentity = A.nextIdentity(root.flow.identities, root.flow.selectedIdentity);
    }

    // A new request: on the monitor the user is working on.
    onFlowChanged: {
        field.text = "";
        root.failures = 0;
        if (!root.flow)
            return;
        // qmllint disable missing-property
        var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        // qmllint enable missing-property
        var screens = Quickshell.screens;
        for (var i = 0; i < screens.length; i++) {
            if (screens[i].name === name)
                root.screen = screens[i];
        }
    }

    // PAM asks: the field gets the keyboard.
    onAskingChanged: {
        if (root.asking)
            Qt.callLater(() => field.forceActiveFocus());
    }

    Connections {
        target: root.flow
        ignoreUnknownSignals: true
        function onAuthenticationFailed() {
            root.failures++;
        }
    }

    visible: open
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-pinentry"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // No anchors: the compositor centres an unanchored layer surface.
    implicitWidth: Tokens.pinentryWidth
    implicitHeight: content.implicitHeight + Tokens.sheetPaddingTop + Tokens.sheetPadding

    Rectangle {
        anchors.fill: parent
        radius: Tokens.sheetRadius
        color: Tokens.menuTint
        border.width: 1
        border.color: Tokens.ccRim

        FocusScope {
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.cancel()
            Keys.onReturnPressed: root.accept()
            Keys.onEnterPressed: root.accept()

            // macOS 27 alert: icon, left-aligned title and text, then
            // full-width capsule buttons with the action on top.
            Column {
                id: content
                x: Tokens.sheetPadding
                y: Tokens.sheetPaddingTop
                width: parent.width - Tokens.sheetPadding * 2
                spacing: Tokens.sheetSpacing

                Glyph {
                    x: Tokens.sheetTextInset
                    implicitSize: Tokens.pinentryIconSize
                    name: "lock"
                }

                Column {
                    width: parent.width
                    spacing: Tokens.sheetButtonGap

                    Text {
                        x: Tokens.sheetTextInset
                        width: parent.width - Tokens.sheetTextInset * 2
                        text: root.open ? A.heading(root.flow.message) : ""
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        color: Tokens.textPrimary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.sheetTitleSize
                        font.weight: Font.Bold
                    }
                    Text {
                        x: Tokens.sheetTextInset
                        width: parent.width - Tokens.sheetTextInset * 2
                        text: {
                            if (!root.open)
                                return "";
                            if (!root.asking && !root.flow.supplementaryIsError) {
                                var w = A.waitingText(root.flow.supplementaryMessage);
                                if (w !== "")
                                    return w;
                            }
                            return "Enter your password to allow this.";
                        }
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        color: Tokens.textSecondary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.panelFontSize
                    }
                    Text {
                        x: Tokens.sheetTextInset
                        width: parent.width - Tokens.sheetTextInset * 2
                        visible: text !== ""
                        text: root.open ? A.errorText(root.flow.supplementaryMessage, root.flow.supplementaryIsError, root.failures) : ""
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        color: Tokens.pinentryError
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.panelFontSize
                    }
                }

                Column {
                    width: parent.width
                    spacing: Tokens.sheetButtonGap

                    // Who authenticates; with several admins, a click picks
                    // the next one.
                    Text {
                        id: who
                        readonly property bool several: root.open && root.flow.identities.length > 1
                        x: Tokens.sheetTextInset
                        width: parent.width - Tokens.sheetTextInset * 2
                        text: root.open ? A.identityLabel(root.flow.selectedIdentity) + (who.several ? "  ⇅" : "") : ""
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        color: Tokens.textSecondary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.panelFontSize
                        MouseArea {
                            anchors.fill: parent
                            enabled: who.several
                            cursorShape: who.several ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.switchIdentity()
                        }
                    }

                    AuthField {
                        id: field
                        focus: true
                        active: root.asking
                        echo: root.asking && root.flow.responseVisible
                        placeholder: root.open ? A.placeholder(root.flow.inputPrompt) : ""
                        onAccepted: root.accept()
                    }
                }

                Column {
                    width: parent.width
                    spacing: Tokens.sheetButtonGap

                    AuthButton {
                        text: "OK"
                        primary: true
                        active: root.asking && field.text !== ""
                        onClicked: root.accept()
                    }
                    AuthButton {
                        text: "Cancel"
                        onClicked: root.cancel()
                    }
                }
            }
        }
    }
}
