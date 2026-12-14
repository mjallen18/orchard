import QtQuick
import "../bar"
import ".."

// A full-width Control Centre module: title over a thin track with a glyph at
// each end (macOS 26). `moved` fires while dragging, `released` on mouse-up.
GlassModule {
    id: root

    property string title: ""
    // Low end glyph; also the mute button when iconClickable.
    property string iconName: ""
    // High end glyph; defaults to the low one drawn larger.
    property string iconNameMax: iconName
    // 0..1 from the real state; ignored while the user is dragging.
    property real value: 0
    readonly property bool dragging: area.pressed
    signal moved(real value)
    signal released
    signal iconClicked
    // The icon doubles as a button (mute) only when something listens.
    property bool iconClickable: false
    // Optional round button at the end of the track (Sound's output list,
    // as on macOS 27); `actionOn` fills it white while its list is open.
    property string actionIcon: ""
    property bool actionOn: false
    signal actionClicked

    width: parent ? parent.width : 0
    // Title, gap, hit strip, each padded — sized from content so they can't overlap.
    height: Tokens.ccSliderPadY * 2 + titleText.implicitHeight + Tokens.ccSliderTitleGap / 2 + Tokens.ccSliderHitHeight
    radius: Tokens.ccModuleRadius

    property real _drag: 0
    readonly property real shown: root.dragging ? root._drag : Math.max(0, Math.min(1, root.value))

    Text {
        id: titleText
        x: Tokens.ccPadding + 2
        y: Tokens.ccSliderPadY
        text: root.title
        color: Tokens.textPrimary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.panelFontSize
        font.weight: Font.DemiBold
    }

    Item {
        id: strip
        x: Tokens.ccPadding
        width: parent.width - Tokens.ccPadding * 2
        height: Tokens.ccSliderHitHeight
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.ccSliderPadY

        Glyph {
            id: lowGlyph
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: Tokens.ccSliderGlyphSize - 2
            name: root.iconName
            color: Tokens.ccSliderGlyph

            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                visible: root.iconClickable
                onClicked: root.iconClicked()
            }
        }
        Rectangle {
            id: actionButton
            visible: root.actionIcon !== ""
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: visible ? Tokens.ccActionSize : 0
            height: Tokens.ccActionSize
            radius: height / 2
            color: root.actionOn ? Tokens.ccDiscOn : (actionMouse.containsMouse ? Tokens.ccIconOffFill : Tokens.ccCardFill)

            Glyph {
                anchors.centerIn: parent
                implicitSize: Tokens.ccSliderGlyphSize
                name: root.actionIcon
                color: root.actionOn ? Tokens.ccGlyphOn : Tokens.ccSliderGlyph
            }
            MouseArea {
                id: actionMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.actionClicked()
            }
        }
        Glyph {
            id: highGlyph
            anchors.right: actionButton.left
            anchors.rightMargin: actionButton.visible ? 10 : 0
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: Tokens.ccSliderGlyphSize + 2
            name: root.iconNameMax
            color: Tokens.ccSliderGlyph
        }

        Rectangle {
            id: track
            anchors.left: lowGlyph.right
            anchors.leftMargin: 10
            anchors.right: highGlyph.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            height: Tokens.ccSliderTrackHeight
            radius: height / 2
            color: Tokens.ccSliderTrack

            Rectangle {
                width: Math.max(parent.height, parent.width * root.shown)
                height: parent.height
                radius: height / 2
                color: Tokens.ccSliderFill

                // Glide to changes from elsewhere (brightness/volume keys);
                // follow the pointer exactly while dragging.
                Behavior on width {
                    enabled: !root.dragging
                    NumberAnimation {
                        duration: Tokens.animFast
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.easing.concat([1, 1])
                    }
                }
            }

            MouseArea {
                id: area
                anchors.fill: parent
                // A thin track is hard to hit: take the whole strip height.
                anchors.topMargin: -(Tokens.ccSliderHitHeight - Tokens.ccSliderTrackHeight) / 2
                anchors.bottomMargin: anchors.topMargin
                preventStealing: true
                function setFrom(mx) {
                    root._drag = Math.max(0, Math.min(1, mx / width));
                    root.moved(root._drag);
                }
                onPressed: mouse => setFrom(mouse.x)
                onPositionChanged: mouse => setFrom(mouse.x)
                onReleased: root.released()
            }
        }
    }
}
