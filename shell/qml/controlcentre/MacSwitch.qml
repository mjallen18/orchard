import QtQuick
import ".."

// A macOS toggle switch: accent capsule with a white knob when on.
Rectangle {
    id: root

    property bool checked: false
    signal toggled

    implicitWidth: 34
    implicitHeight: 20
    radius: height / 2
    color: checked ? Tokens.accent : Tokens.ccIconOffFill

    Rectangle {
        width: parent.height - 4
        height: width
        radius: width / 2
        y: 2
        x: root.checked ? parent.width - width - 2 : 2
        color: "white"
        Behavior on x {
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        onClicked: root.toggled()
    }
}
