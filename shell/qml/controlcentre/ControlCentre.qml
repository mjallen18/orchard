pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import "../services"
import ".."
import "../bar"
import "../lib/icons.js" as Icons
import "../lib/ccmodel.js" as Model
import "../lib/menu.js" as Menu
import "../lib/vpn.js" as Vpn

// Control Centre: a layer-shell panel (`orchard-controlcentre`, blurred by the
// Hyprland layer rule) hanging under the bar at the top right.
PanelWindow {
    id: root

    property bool open: false
    // The shared Focus service (owned at ShellRoot).
    property var focus: null
    // The shared VPN service (services/Vpn.qml); its module hides without networks.
    property var vpn: null
    // "wifi" | "bluetooth" | "sound" | "" -- which picker is expanded.
    property string picker: ""
    // The picker drawn in the expanded module: follows `picker`, but keeps the
    // last one while the module animates closed so its content stays put.
    property string shownPicker: ""
    onPickerChanged: if (picker !== "") shownPicker = picker

    // When the panel last closed, and the picker it showed then: the focus
    // grab closes it on the press of a click on the bar, before the bar
    // button's click arrives (see lib/menu.js reopenAllowed).
    property real closedAt: 0
    property string closedPicker: ""

    function toggle() {
        if (open)
            open = false;
        else if (Menu.reopenAllowed(closedAt, Date.now(), Tokens.reopenGuardMs))
            open = true;
    }
    // Open straight to a list (the bar's Wi-Fi/Bluetooth glyphs); a second
    // click on the same glyph closes the panel.
    function openPicker(name) {
        if (open && picker === name) {
            open = false;
            return;
        }
        if (!open && closedPicker === name && !Menu.reopenAllowed(closedAt, Date.now(), Tokens.reopenGuardMs))
            return;
        open = true;
        picker = name;
    }

    // Wi-Fi state, derived from the first Wi-Fi device.
    property var wifiDevice: null
    property string wifiConnectedName: ""
    property real wifiStrength: 0

    function refreshWifi() {
        var dev = null;
        // The linter cannot resolve ObjectModel.values on this model type.
        // qmllint disable missing-property
        var devs = Networking.devices.values;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi) {
                dev = devs[i];
                break;
            }
        }
        var name = "";
        var strength = 0;
        if (dev) {
            var nets = dev.networks.values;
            // qmllint enable missing-property
            for (var j = 0; j < nets.length; j++) {
                if (nets[j].connected) {
                    name = nets[j].name;
                    strength = Math.max(strength, nets[j].signalStrength);
                }
            }
        }
        wifiDevice = dev;
        wifiConnectedName = name;
        wifiStrength = strength;
    }

    // Bluetooth state, derived from the default adapter.
    readonly property var adapter: Bluetooth.defaultAdapter
    property var btConnected: []

    function refreshBluetooth() {
        var names = [];
        if (root.adapter) {
            // qmllint disable missing-property
            var devs = root.adapter.devices.values;
            // qmllint enable missing-property
            for (var i = 0; i < devs.length; i++) {
                if (devs[i].connected)
                    names.push(devs[i].name);
            }
        }
        btConnected = names;
    }

    onAdapterChanged: refreshBluetooth()
    Component.onCompleted: {
        refreshWifi();
        refreshBluetooth();
    }

    readonly property var wifiState: Model.wifiTile(root.wifiDevice ? {
        enabled: Networking.wifiEnabled,
        hardwareEnabled: Networking.wifiHardwareEnabled,
        connectedName: root.wifiConnectedName !== "" ? root.wifiConnectedName : null
    } : null)
    readonly property var btState: Model.bluetoothTile({
        present: root.adapter !== null,
        enabled: root.adapter ? root.adapter.enabled : false,
        connected: root.btConnected
    })

    Connections {
        target: Networking.devices
        function onValuesChanged() { root.refreshWifi(); }
    }
    Instantiator {
        model: root.wifiDevice ? root.wifiDevice.networks : null
        delegate: QtObject {
            id: wifiWatcher
            required property var modelData
            readonly property bool c: modelData.connected
            readonly property real s: modelData.signalStrength
            onCChanged: root.refreshWifi()
            onSChanged: root.refreshWifi()
        }
    }
    Connections {
        target: root.adapter ? root.adapter.devices : null
        function onValuesChanged() { root.refreshBluetooth(); }
    }
    Instantiator {
        model: root.adapter ? root.adapter.devices : null
        delegate: QtObject {
            id: btWatcher
            required property var modelData
            readonly property bool c: modelData.connected
            readonly property string n: modelData.name
            onCChanged: root.refreshBluetooth()
            onNChanged: root.refreshBluetooth()
        }
    }

    onOpenChanged: if (!open) {
        closedAt = Date.now();
        closedPicker = picker;
        picker = "";
    }

    // Sound: bind the default sink so its audio.volume/muted are live.
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    // Brightness devices: the display uses the first backlight-class device
    // (no name); the keyboard backlight is Tokens.keyboardBacklight.
    Brightness {
        id: display
        // No name: the first backlight-class device, so any laptop panel.
        minPercent: 1
        exponent: Tokens.displayExponent
        active: root.open
    }
    Brightness {
        id: keyboard
        device: Tokens.keyboardBacklight
        active: root.open
    }

    // Stay mapped while the fade-out runs.
    visible: open || panel.opacity > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-controlcentre"
    WlrLayershell.layer: WlrLayer.Overlay
    // The keyboard while open, as on macOS: Escape closes it at once (on
    // demand focus only arrived after a click inside), and the inline Wi-Fi
    // password field takes typing.
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        right: true
    }
    // The linter has no member info for Quickshell's opaque Margins type.
    // qmllint disable missing-property
    margins {
        top: Tokens.barHeight + Tokens.ccTopGap
        right: Tokens.ccRightMargin
    }
    // qmllint enable missing-property
    implicitWidth: Tokens.ccWidth
    // A fixed size: the full height under the bar. Resizing a layer surface is
    // a compositor round trip, so a surface that followed the content made
    // the picker animation rubberband, and even one resize as a list opened
    // showed as a hitch on every reopen. The empty part is transparent (not
    // blurred) and the input mask below leaves it click-through.
    // qmllint disable missing-property
    implicitHeight: (root.screen ? root.screen.height : 1117) - Tokens.barHeight - Tokens.ccTopGap
    // qmllint enable missing-property
    mask: Region {
        item: content
    }

    HyprlandFocusGrab {
        windows: [root]
        active: root.open
        onCleared: root.open = false
    }

    Item {
        id: panel
        // Inert once closing: see MenuSurface. A click on the bar after
        // hovering a tile otherwise reaches that tile as the grab clears.
        enabled: root.open
        width: parent.width
        height: parent.height - Tokens.ccSlide
        y: root.open ? 0 : -Tokens.ccSlide
        opacity: root.open ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.easing.concat([1, 1])
            }
        }

        FocusScope {
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.open = false

            // No outer panel: each module floats on its own glass (macOS 26).
            Column {
                id: content
                width: parent.width
                spacing: Tokens.ccGap

                Row {
                    spacing: Tokens.ccGap

                    Column {
                        spacing: Tokens.ccGap

                        Tile {
                            title: "Wi-Fi"
                            subtitle: root.wifiState.subtitle
                            iconName: Icons.wifiIcon(root.wifiState.on, root.wifiConnectedName !== "", root.wifiStrength)
                            on: root.wifiState.on
                            tileEnabled: root.wifiState.enabled
                            expanded: root.picker === "wifi"
                            onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                            onExpandRequested: root.picker = root.picker === "wifi" ? "" : "wifi"
                        }
                        Tile {
                            title: "Bluetooth"
                            subtitle: root.btState.subtitle
                            iconName: Icons.bluetoothIcon(root.adapter !== null, root.btState.on, root.btConnected.length > 0)
                            on: root.btState.on
                            tileEnabled: root.btState.enabled
                            expanded: root.picker === "bluetooth"
                            onToggled: root.adapter.enabled = !root.adapter.enabled
                            onExpandRequested: root.picker = root.picker === "bluetooth" ? "" : "bluetooth"
                        }
                    }

                    NowPlaying {}
                }

                Row {
                    spacing: Tokens.ccGap

                    Tile {
                        title: "Focus"
                        subtitle: root.focus && root.focus.on ? "Do Not Disturb" : ""
                        iconName: "focus"
                        on: root.focus ? root.focus.on : false
                        expandable: false
                        onToggled: if (root.focus) root.focus.toggle()
                    }
                    CircleButton {
                        iconName: "screenshot"
                        onClicked: {
                            root.open = false;
                            // Let the panel fade before the selection starts.
                            Quickshell.execDetached(["sh", "-c", "sleep 0.3; exec orchard-screenshot area"]);
                        }
                    }
                    CircleButton {
                        iconName: "lock"
                        onClicked: {
                            root.open = false;
                            Quickshell.execDetached(["loginctl", "lock-session"]);
                        }
                    }
                }

                // VPN: one capsule per Nebula network (macOS's VPN module),
                // two to a row. The disc and the label both toggle it.
                Grid {
                    visible: root.vpn !== null && root.vpn.present
                    columns: 2
                    spacing: Tokens.ccGap

                    Repeater {
                        model: root.vpn ? root.vpn.names : []
                        delegate: Tile {
                            id: vpnTile
                            required property string modelData
                            readonly property string vpnState: root.vpn.stateOf(vpnTile.modelData)
                            title: vpnTile.modelData
                            subtitle: Vpn.tileSubtitle(vpnTile.vpnState)
                            iconName: "vpn"
                            on: Vpn.isOn(vpnTile.vpnState)
                            tileEnabled: !root.vpn.busy(vpnTile.modelData)
                            expandable: false
                            onToggled: root.vpn.toggle(vpnTile.modelData, !vpnTile.on)
                        }
                    }
                }

                // The expanded picker: a full-width module under the tiles.
                GlassModule {
                    id: pickerModule
                    visible: height > 0
                    width: parent.width
                    height: root.picker !== "" ? pickerColumn.implicitHeight + 20 : 0
                    opacity: root.picker !== "" ? 1 : 0
                    radius: Tokens.ccModuleRadius
                    clip: true
                    onHeightChanged: if (height === 0) root.shownPicker = ""

                    Behavior on height {
                        NumberAnimation {
                            duration: Tokens.animMed
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.easing.concat([1, 1])
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: Tokens.animFast }
                    }

                    Column {
                        id: pickerColumn
                        x: Tokens.ccPadding / 2
                        y: 10
                        width: parent.width - Tokens.ccPadding

                        WifiPicker {
                            visible: root.shownPicker === "wifi"
                            height: visible ? implicitHeight : 0
                            device: root.wifiDevice
                            onSettingsRequested: {
                                Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", "wifi"]);
                                root.open = false;
                            }
                        }
                        BluetoothPicker {
                            visible: root.shownPicker === "bluetooth"
                            height: visible ? implicitHeight : 0
                            adapter: root.adapter
                            onSettingsRequested: {
                                Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", "bluetooth"]);
                                root.open = false;
                            }
                        }
                        SoundPicker {
                            visible: root.shownPicker === "sound"
                            height: visible ? implicitHeight : 0
                            onSettingsRequested: {
                                Quickshell.execDetached(["pavucontrol"]);
                                root.open = false;
                            }
                        }
                    }
                }

                SliderCard {
                    visible: display.available
                    title: "Display"
                    iconName: "sun"
                    value: display.value
                    onMoved: v => display.set(v)
                    onReleased: display.flush()
                }
                SliderCard {
                    visible: keyboard.available
                    title: "Keyboard Brightness"
                    iconName: "keyboard-brightness"
                    value: keyboard.value
                    onMoved: v => keyboard.set(v)
                    onReleased: keyboard.flush()
                }
                // Hidden when there is no default sink.
                SliderCard {
                    visible: root.sink !== null && root.sink.audio !== null
                    title: "Sound"
                    iconName: root.sink && root.sink.audio && root.sink.audio.muted ? "speaker-muted" : "speaker-1"
                    iconNameMax: "speaker-3"
                    iconClickable: true
                    value: root.sink && root.sink.audio ? root.sink.audio.volume : 0
                    onMoved: v => {
                        if (root.sink && root.sink.audio) {
                            root.sink.audio.muted = false;
                            root.sink.audio.volume = v;
                        }
                    }
                    onIconClicked: root.sink.audio.muted = !root.sink.audio.muted
                    // The output list, as macOS 27's button at the end of Sound.
                    actionIcon: "output-speakers"
                    actionOn: root.picker === "sound"
                    onActionClicked: root.picker = root.picker === "sound" ? "" : "sound"
                }
            }
        }
    }
}
