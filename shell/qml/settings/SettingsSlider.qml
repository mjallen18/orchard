pragma ComponentBehavior: Bound
import QtQuick
import ".."

// A macOS form slider: thin track, accent fill, round white knob. `value`
// is 0..1 and follows the source until dragged; `moved` fires while
// dragging, `committed` on release. `steps` > 0 snaps to that many stops.
Item {
    id: root

    property real value: 0
    property int steps: 0
    readonly property bool dragging: area.pressed
    property real _drag: 0
    readonly property real shown: root.dragging ? root._drag : Math.max(0, Math.min(1, root.value))
    signal moved(real v)
    signal committed(real v)

    implicitWidth: 200
    implicitHeight: 22

    function at(x) {
        var v = Math.max(0, Math.min(1, (x - knob.width / 2) / (root.width - knob.width)));
        if (root.steps > 0)
            v = Math.round(v * root.steps) / root.steps;
        return v;
    }

    Rectangle {
        id: track
        x: knob.width / 2
        width: root.width - knob.width
        height: 4
        radius: 2
        anchors.verticalCenter: parent.verticalCenter
        color: Qt.rgba(1, 1, 1, 0.16)

        Rectangle {
            width: track.width * root.shown
            height: parent.height
            radius: parent.radius
            color: Tokens.accent
        }
    }

    Repeater {
        model: root.steps > 0 && root.steps <= 12 ? root.steps + 1 : 0
        delegate: Rectangle {
            required property int index
            x: knob.width / 2 + track.width * index / root.steps - 1
            y: track.y + track.height + 4
            width: 2
            height: 4
            radius: 1
            color: Qt.rgba(1, 1, 1, 0.3)
        }
    }

    Rectangle {
        id: knob
        width: 20
        height: 20
        radius: 10
        x: (root.width - width) * root.shown
        anchors.verticalCenter: parent.verticalCenter
        color: "white"
        border.width: 0.5
        border.color: Qt.rgba(0, 0, 0, 0.3)
    }

    MouseArea {
        id: area
        anchors.fill: parent
        preventStealing: true
        onPressed: mouse => {
            root._drag = root.at(mouse.x);
            root.moved(root._drag);
        }
        onPositionChanged: mouse => {
            var v = root.at(mouse.x);
            if (v !== root._drag) {
                root._drag = v;
                root.moved(v);
            }
        }
        onReleased: root.committed(root._drag)
    }
}
