pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."
import "../lib/layout.js" as Layout
import "../lib/appmenu.js" as AppMenuLib
import "../lib/fullscreen.js" as F

PanelWindow {
    id: bar

    signal controlCentreRequested
    signal notificationCentreRequested
    // A screen recording is running; its stop button was pressed.
    property bool recording: false
    signal stopRecordingRequested
    property bool notificationCentreOpen: false
    property bool controlCentreOpen: false
    property bool focusOn: false
    property bool caffeineOn: false
    // The shared VPN service (services/Vpn.qml), for the status indicator.
    property var vpn: null
    // The shared Wi-Fi service (services/Wifi.qml), for the status icon.
    property var wifi: null
    // The shared Bluetooth service (services/BluetoothDevices.qml).
    property var bt: null
    // services/Preferences.qml: the clock's look.
    property var prefs: null
    // Set from the wallpaper's brightness under the bar.
    property bool textDark: false
    readonly property color fg: textDark ? Tokens.barTextDarkColor : Tokens.barTextLightColor
    readonly property color hover: textDark ? Tokens.barHoverDark : Tokens.barHoverLight
    // The wallpaper under the bar is too busy for clear text: show a faint
    // fill, blurred behind by the compositor.
    property bool backdrop: false
    signal pickerRequested(string name)
    signal appleMenuRequested
    // An app is fullscreen on this screen, so the bar is behind it; while
    // `revealed` (the pointer rested on the top edge, bar/BarReveal.qml) it
    // sits on the overlay layer above that app, and goes back after the
    // pointer has left it (revealReleased).
    property bool covered: false
    property bool revealed: false
    signal revealReleased
    readonly property bool menuOpen: menu.open || trayMenu.open

    // Focused window as the compositor reports it; null on an empty desktop.
    readonly property var active: ToplevelManager.activeToplevel
    readonly property string appClass: active ? active.appId : ""
    readonly property string appTitle: active ? active.title : ""

    color: "transparent"
    implicitHeight: Tokens.barHeight
    exclusiveZone: Tokens.barHeight
    WlrLayershell.namespace: "orchard-bar"
    WlrLayershell.layer: bar.covered && bar.revealed ? WlrLayer.Overlay : WlrLayer.Top
    anchors {
        top: true
        left: true
        right: true
    }

    // Only the configured output has a notch; other monitors use the full width.
    // qmllint disable missing-property
    readonly property var notch: Layout.notchFor(
        screen ? screen.name : "", Machine.notchOutput, Machine.notchLeft, Machine.notchRight)
    // qmllint enable missing-property
    readonly property bool hasNotch: notch !== null
    readonly property real notchL: hasNotch ? notch.left : width
    readonly property real notchR: hasNotch ? notch.right : 0

    // Left items start at barPaddingX and must end before the notch.
    readonly property var fit: Layout.fitBeforeNotch(
        Tokens.barPaddingX, [logo.width, nameText.implicitWidth], Tokens.barLogoGap, bar.notchL)
    readonly property real nameX: Tokens.barPaddingX + logo.width + Tokens.barLogoGap

    // No background: macOS 26's default bar is clear over the wallpaper,
    // except over a busy one (`backdrop`), where a faint fill brings the
    // compositor blur in. Fully transparent pixels are never blurred.
    Rectangle {
        anchors.fill: parent
        color: bar.textDark ? Tokens.barBackdropLight : Tokens.barBackdropDark
        opacity: bar.backdrop ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: 200
            }
        }
    }

    Item {
        anchors.fill: parent

        HoverHandler {
            id: barHover
        }
        Timer {
            id: hideTimer
            interval: F.HIDE_DELAY_MS
            running: bar.covered && bar.revealed && !barHover.hovered && !bar.menuOpen
                && !bar.controlCentreOpen && !bar.notificationCentreOpen
            onTriggered: bar.revealReleased()
        }

        // The notch strip stays empty: nothing below is laid out inside it.
        Item {
            id: logo
            x: Tokens.barPaddingX
            anchors.verticalCenter: parent.verticalCenter
            width: Tokens.iconSize + Tokens.barItemPaddingX * 2
            height: Tokens.barItemHeight

            Rectangle {
                anchors.fill: parent
                radius: Tokens.barItemRadius
                color: logoMouse.containsMouse ? bar.hover : "transparent"
            }
            Glyph {
                anchors.centerIn: parent
                name: "apple-logo"
                color: bar.fg
            }
            MouseArea {
                id: logoMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: bar.appleMenuRequested()
            }
        }

        Item {
            id: nameButton
            x: bar.nameX
            anchors.verticalCenter: parent.verticalCenter
            width: bar.fit.visible >= 2 ? nameText.implicitWidth + Tokens.barItemPaddingX * 2
                   : Math.max(0, bar.notchL - bar.nameX)
            height: Tokens.barItemHeight
            visible: width > Tokens.barItemPaddingX * 2 + 20

            Rectangle {
                anchors.fill: parent
                radius: Tokens.barItemRadius
                color: nameMouse.containsMouse || menu.open ? bar.hover : "transparent"
            }
            Text {
                id: nameText
                x: Tokens.barItemPaddingX
                width: Math.min(implicitWidth, parent.width - Tokens.barItemPaddingX * 2)
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: AppMenuLib.displayName(bar.appClass)
                color: bar.fg
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.barFontSize
                font.weight: Tokens.barFontWeightApp
            }
            MouseArea {
                id: nameMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: menu.toggle()
            }
        }

        StatusArea {
            anchors.right: parent.right
            anchors.rightMargin: Tokens.barPaddingX
            anchors.verticalCenter: parent.verticalCenter
            maxWidth: bar.width - bar.notchR - Tokens.barPaddingX * 2
            controlCentreOpen: bar.controlCentreOpen
            notificationCentreOpen: bar.notificationCentreOpen
            focusOn: bar.focusOn
            caffeineOn: bar.caffeineOn
            vpn: bar.vpn
            wifi: bar.wifi
            bt: bar.bt
            prefs: bar.prefs
            recording: bar.recording
            onStopRecordingRequested: bar.stopRecordingRequested()
            fg: bar.fg
            hover: bar.hover
            onPickerRequested: name => bar.pickerRequested(name)
            onControlCentreRequested: bar.controlCentreRequested()
            onNotificationCentreRequested: bar.notificationCentreRequested()
            openTrayItem: trayMenu.open ? trayMenu.trayItem : null
            onTrayMenuRequested: (item, x) => trayMenu.toggleFor(item, x)
        }
    }

    TrayMenu {
        id: trayMenu
        screen: bar.screen
    }

    AppMenu {
        id: menu
        screen: bar.screen
        appClass: bar.appClass
        appTitle: bar.appTitle
        anchorX: nameButton.x
    }
}
