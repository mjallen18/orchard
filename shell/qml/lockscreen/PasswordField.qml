import QtQuick
import Quickshell.Io
import ".."
import "../controlcentre"
import "../lib/lock.js" as L

// Glass password capsule with a Caps Lock indicator, a message line beneath
// and a horizontal shake on failure. The host owns authentication: it listens
// for submitted(), then calls fail() on a wrong password.
Item {
    id: root

    // Authentication in flight: input is ignored and the field dims.
    property bool busy: false
    // PAM / greetd text shown under the field (untrusted: plain text).
    property string message: ""
    property bool messageIsError: false
    property bool capsLock: false
    property color fill: Tokens.ccCardFill
    readonly property alias text: input.text

    signal submitted(string text)

    function clear() {
        input.text = "";
    }

    function fail() {
        input.text = "";
        input.forceActiveFocus();
        shake.restart();
    }

    function focusInput() {
        input.forceActiveFocus();
    }

    implicitWidth: Tokens.lockFieldWidth
    implicitHeight: Tokens.lockFieldHeight + messageText.implicitHeight + Tokens.lockMessageGap

    Item {
        id: shaker
        width: Tokens.lockFieldWidth
        height: Tokens.lockFieldHeight
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: root.busy ? 0.6 : 1

        // Offset from centre; animated by the shake.
        transform: Translate { id: offset }

        GlassModule {
            anchors.fill: parent
            radius: height / 2
            color: root.fill
        }

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: height / 2
            anchors.rightMargin: height / 2 + (caps.visible ? caps.width : 0)
            verticalAlignment: TextInput.AlignVCenter
            echoMode: TextInput.Password
            color: Tokens.lockInk
            selectionColor: Tokens.lockSelection
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.lockNameFont
            clip: true
            focus: true
            readOnly: root.busy

            Keys.onPressed: event => {
                capsProbe.refresh();
                if (event.key === Qt.Key_Escape) {
                    root.clear();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (!root.busy && input.text !== "")
                        root.submitted(input.text);
                    event.accepted = true;
                }
            }
            // Caps Lock itself toggles on press; its LED state is current by release.
            Keys.onReleased: capsProbe.refresh()

            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: input.text === ""
                text: "Enter Password"
                color: Tokens.lockInkSecondary
                font: input.font
            }
        }

        Text {
            id: caps
            anchors.right: parent.right
            anchors.rightMargin: parent.height / 2
            anchors.verticalCenter: parent.verticalCenter
            visible: root.capsLock
            text: "⇪"
            color: Tokens.lockInk
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.lockNameFont
        }
    }

    Text {
        id: messageText
        anchors.top: shaker.bottom
        anchors.topMargin: Tokens.lockMessageGap
        anchors.horizontalCenter: parent.horizontalCenter
        width: Tokens.lockMessageWidth
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: root.message
        color: root.messageIsError ? Tokens.lockError : Tokens.lockInkSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.lockMessageFont
    }

    SequentialAnimation {
        id: shake
        // Quarter-cycles 1:2:2:2:1 of lockShakeMs (sums to exactly lockShakeMs).
        readonly property real unit: Tokens.lockShakeMs / 8
        NumberAnimation { target: offset; property: "x"; to: Tokens.lockShakePx; duration: shake.unit }
        NumberAnimation { target: offset; property: "x"; to: -Tokens.lockShakePx; duration: shake.unit * 2 }
        NumberAnimation { target: offset; property: "x"; to: Tokens.lockShakePx; duration: shake.unit * 2 }
        NumberAnimation { target: offset; property: "x"; to: -Tokens.lockShakePx; duration: shake.unit * 2 }
        NumberAnimation { target: offset; property: "x"; to: 0; duration: shake.unit }
    }

    // One hyprctl run per key event; never polled.
    Process {
        id: capsProbe
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: root.capsLock = L.capsLockOn(text)
        }
        function refresh() {
            if (!running)
                running = true;
        }
    }
}
