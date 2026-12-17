pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../auth"
import "../bar"
import "../lib/pinentry.js" as P

// The YubiKey PIN / passphrase dialog: the first prompt of the Pinentry
// service (orchard-pinentry, run by gpg-agent and yubikey-agent). A centred
// overlay sheet like Force Quit, with exclusive keyboard focus while it is
// up: Return answers OK, Escape cancels. Typed text is cleared as soon as
// it is answered and never leaves this file except through `answer`.
PanelWindow {
    id: root

    property var service: null
    readonly property var req: root.service ? root.service.current : null
    readonly property bool open: root.req !== null
    readonly property bool isPin: root.open && root.req.kind === "pin"
    readonly property bool hasRepeat: root.isPin && root.req.repeat !== ""
    readonly property bool canSubmit: P.canSubmit(root.req, field.text, repeatField.text)

    function accept() {
        if (!root.open || !root.canSubmit)
            return;
        var value = root.isPin ? field.text : "";
        root.clearFields();
        root.service.answer(true, value, false);
    }

    function cancel(notok) {
        if (!root.open)
            return;
        root.clearFields();
        root.service.answer(false, "", notok === true);
    }

    function clearFields() {
        field.text = "";
        repeatField.text = "";
    }

    // A new prompt: on the monitor the user is working on, field focused.
    onReqChanged: {
        root.clearFields();
        if (!root.open)
            return;
        // qmllint disable missing-property
        var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        // qmllint enable missing-property
        var screens = Quickshell.screens;
        for (var i = 0; i < screens.length; i++) {
            if (screens[i].name === name)
                root.screen = screens[i];
        }
        Qt.callLater(() => {
            if (root.isPin)
                field.forceActiveFocus();
        });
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
            id: scope
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.cancel(false)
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
                    name: root.open && P.isSecurityKey(root.req) ? "shield" : "lock"
                }

                Column {
                    width: parent.width
                    spacing: Tokens.sheetButtonGap

                    Text {
                        x: Tokens.sheetTextInset
                        width: parent.width - Tokens.sheetTextInset * 2
                        text: root.open ? P.heading(root.req) : ""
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
                        visible: text !== ""
                        text: root.open ? P.body(root.req) : ""
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        color: Tokens.textSecondary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.panelFontSize
                    }
                    // The agent's error for this attempt ("Bad PIN").
                    Text {
                        x: Tokens.sheetTextInset
                        width: parent.width - Tokens.sheetTextInset * 2
                        visible: text !== ""
                        text: !root.open ? "" : root.hasRepeat && repeatField.text !== "" && !root.canSubmit ? (root.req.repeaterror || "The entries don't match.") : root.req.error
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
                    visible: root.isPin

                    AuthField {
                        id: field
                        focus: true
                        placeholder: root.open ? P.placeholder(root.req) : ""
                        onAccepted: root.hasRepeat ? repeatField.forceActiveFocus() : root.accept()
                    }
                    AuthField {
                        id: repeatField
                        visible: root.hasRepeat
                        placeholder: root.hasRepeat ? P.label(root.req.repeat.replace(/[:\s]+$/, ""), "Verify") : ""
                        onAccepted: root.accept()
                    }
                }

                Column {
                    width: parent.width
                    spacing: Tokens.sheetButtonGap

                    AuthButton {
                        text: root.open ? P.label(root.req.ok, "OK") : ""
                        primary: true
                        active: root.canSubmit
                        onClicked: root.accept()
                    }
                    AuthButton {
                        visible: root.open && root.req.kind === "confirm" && root.req.notok !== ""
                        text: root.open ? P.label(root.req.notok, "") : ""
                        onClicked: root.cancel(true)
                    }
                    AuthButton {
                        visible: root.open && root.req.kind !== "message"
                        text: root.open ? P.label(root.req.cancel, "Cancel") : ""
                        onClicked: root.cancel(false)
                    }
                }
            }
        }
    }
}
