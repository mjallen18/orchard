pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "auth"
import "bar"
import "controlcentre"
import "dock"
import "forcequit"
import "hotcorners"
import "missioncontrol"
import "notifications"
import "osd"
import "pinentry"
import "snap"
import "screenshot"
import "settings"
import "services"
import "spotlight"
import "switcher"

ShellRoot {
    id: root
    // Every Control Centre closes on this (the Notification Centre opening).
    signal closeControlCentres
    // From IPC (e.g. `qs ipc call controlcentre open wifi`), so panels can be
    // opened without the pointer: screenshots, testing, key bindings.
    signal ipcControlCentre(bool open, string picker)
    signal ipcAppleMenu(bool open)
    // Mission Control opens on the focused monitor only.
    signal ipcMissionControl
    signal ipcMissionControlClose

    // True while the bar and Dock are unmapped (`qs ipc call chrome hide`), so
    // a window can cover the whole screen: Hyprland draws floating windows
    // below the top layer, and a real fullscreen window covers only its own
    // monitor.
    property bool chromeHidden: false

    // screen name -> true while that screen's Control Centre is open.
    property var ccOpen: ({})
    readonly property bool anyCcOpen: Object.keys(root.ccOpen).length > 0

    // screen name -> true while that screen's Control Centre shows the
    // Wi-Fi list.
    property var wifiListShown: ({})

    // A copy of map `m` with screen `name` set (on) or removed.
    function withScreen(m, name, on) {
        var c = Object.assign({}, m);
        if (on)
            c[name] = true;
        else
            delete c[name];
        return c;
    }
    function setCcOpen(name, open) {
        root.ccOpen = root.withScreen(root.ccOpen, name, open);
    }

    Windows {
        id: windowsService
    }

    // Which screens an app is fullscreen on, for the bar's reveal.
    Fullscreen {
        id: fullscreenService
    }

    Launcher {
        id: launcherService
        windows: windowsService
    }

    // User settings: Nix (or hand-written) defaults, System Settings' overrides.
    Preferences {
        id: preferencesService
    }

    // Keyboard and trackpad settings reach Hyprland through this.
    CompositorSettings {
        prefs: preferencesService
    }

    // Idle timers and Night Shift reach their daemons through this.
    ServiceSettings {
        prefs: preferencesService
    }

    // System Settings > Appearance: the shell's own look, and apps'
    // through orchard-theme.
    ThemeSettings {
        id: themeSettings
        prefs: preferencesService
    }
    Binding {
        target: Tokens
        property: "dark"
        value: themeSettings.dark
    }
    Binding {
        target: Tokens
        property: "accentName"
        value: themeSettings.accentName
    }

    DockState {
        id: dockStateService
        prefs: preferencesService
    }

    DesktopState {
        id: desktopStateService
        prefs: preferencesService
    }

    // Nebula VPN state for the VPN pane, the Control Centre and the bar.
    Vpn {
        id: vpnService
        detailed: root.anyCcOpen || settingsWindow.vpnShown
    }

    // The screenshot toolbar (Cmd+Shift+5) and recordings.
    Screenshot {
        id: screenshotService
        prefs: preferencesService
    }
    Toolbar {
        service: screenshotService
    }
    // `qs ipc call screenshot toolbar` opens it (or stops a recording).
    IpcHandler {
        target: "screenshot"
        function toolbar(): void {
            screenshotService.toggleToolbar();
        }
        function open(): void {
            screenshotService.openToolbar();
        }
        function stopRecording(): void {
            screenshotService.stopRecording();
        }
    }

    // CUPS queues for the Printers pane.
    Printers {
        id: printersService
        detailed: settingsWindow.printersShown
    }

    // The Wi-Fi device for the bar, the Control Centre and the Wi-Fi pane.
    Wifi {
        id: wifiService
        listing: root.anyCcOpen || settingsWindow.wifiShown
        scanning: Object.keys(root.wifiListShown).length > 0 || settingsWindow.wifiShown
    }

    // The Bluetooth adapter for the bar, the Control Centre and the pane.
    BluetoothDevices {
        id: btService
        discovering: settingsWindow.bluetoothShown
    }

    AutoBrightness {
        id: autoBrightnessService
        desktopState: desktopStateService
    }

    KeyboardBacklight {
        id: keyboardBacklightService
        desktopState: desktopStateService
        light: autoBrightnessService
    }

    IpcHandler {
        target: "brightness"
        // hypridle reports its idle dim (true) and the restore (false), so
        // automatic brightness neither fights nor learns from the dim, and
        // the keyboard backlight fades off meanwhile.
        function setIdle(idle: bool): void {
            autoBrightnessService.idle = idle;
            keyboardBacklightService.idle = idle;
        }
    }

    Focus {
        id: focusService
        prefs: preferencesService
    }

    NightShift {
        id: nightShiftService
    }

    Caffeine {
        id: caffeineService
        windows: windowsService
    }

    BatteryWarning {}

    Notifications {
        id: notificationsService
        launcher: launcherService
        windows: windowsService
        focusSource: focusService
        prefs: preferencesService
        controlCentreOpen: root.anyCcOpen
    }

    Banners {
        notifications: notificationsService
    }

    Clipboard {
        id: clipboardService
        prefs: preferencesService
    }
    Spotlight {
        id: spotlight
        windows: windowsService
        launcher: launcherService
        clipboard: clipboardService
        onOpenChanged: if (open)
            nc.open = false
    }

    NotificationCentre {
        id: nc
        notifications: notificationsService
        prefs: preferencesService
        onOpenChanged: if (open) {
            spotlight.open = false;
            root.closeControlCentres();
        }
    }

    // `qs ipc call preferences set dock.magnify true`: values are JSON.
    IpcHandler {
        target: "preferences"
        function get(key: string): string {
            return JSON.stringify(preferencesService.value(key));
        }
        function set(key: string, json: string): string {
            var v;
            try {
                v = JSON.parse(json);
            } catch (e) {
                return "error: not JSON";
            }
            return preferencesService.set(key, v) ? "ok" : "error: not a value for " + key;
        }
        function reset(key: string): void {
            preferencesService.reset(key);
        }
        function exportNix(): string {
            return preferencesService.exportNix();
        }
        // As System Settings > General's Export to Nix: saves and copies.
        function saveExport(): string {
            return preferencesService.saveExport();
        }
    }

    // `qs ipc call chrome hide|show`: for a window that spans monitors.
    IpcHandler {
        target: "chrome"
        function hide(): void {
            root.chromeHidden = true;
        }
        function show(): void {
            root.chromeHidden = false;
        }
    }

    IpcHandler {
        target: "notifications"
        function toggle(): void {
            nc.toggle();
        }
    }

    IpcHandler {
        target: "spotlight"
        function toggle(): void {
            // Ignored while the switcher holds the keyboard.
            if (!switcher.active) {
                nc.open = false;
                spotlight.toggle();
            }
        }
        // Spotlight showing the clipboard history.
        function clipboard(): void {
            if (!switcher.active) {
                nc.open = false;
                spotlight.openClipboard();
            }
        }
    }

    IpcHandler {
        target: "controlcentre"
        // picker: "" for the tiles, or "wifi" / "bluetooth" / "sound".
        function open(picker: string): void {
            nc.open = false;
            root.ipcControlCentre(true, picker);
        }
        function close(): void {
            root.ipcControlCentre(false, "");
        }
    }

    Osd {
        id: osd
        suppressed: root.anyCcOpen
    }

    SnapPreview {
        id: snapPreview
    }

    // Hyprland's window-drag handler (hypr/base.lua) during a drag: the box
    // the window would snap to (global logical coordinates), or none.
    IpcHandler {
        target: "snap"
        function preview(n: int, monitor: string, x: int, y: int, w: int, h: int): void {
            snapPreview.preview(n, monitor, x, y, w, h);
        }
        function clear(n: int): void {
            snapPreview.clear(n);
        }
    }

    // The media keys call this after changing the level: kind is "volume",
    // "display" or "keyboard". Not named `show`: `qs ipc call osd show …`
    // parses `show` as qs's own `ipc show` subcommand and fails.
    ForceQuit {
        id: forceQuit
        windows: windowsService
    }

    IpcHandler {
        target: "forcequit"
        function open(): void {
            spotlight.open = false;
            forceQuit.show();
        }
    }

    IpcHandler {
        target: "osd"
        function flash(kind: string): void {
            osd.show(kind);
        }
    }

    IpcHandler {
        target: "applemenu"
        function open(): void {
            root.ipcAppleMenu(true);
        }
        function close(): void {
            root.ipcAppleMenu(false);
        }
    }

    Switcher {
        id: switcher
        windows: windowsService
    }

    // BlueZ pairing agent: a request brings up System Settings > Bluetooth,
    // where it shows as a sheet (macOS shows a pairing dialog).
    BluetoothAgent {
        id: btAgentService
        onRequested: {
            spotlight.open = false;
            nc.open = false;
            root.closeControlCentres();
            settingsWindow.show("bluetooth");
        }
    }

    // YubiKey PINs and key passphrases from gpg-agent and yubikey-agent
    // (orchard-pinentry): a centred dialog with keyboard focus. Panels that
    // hold the keyboard close so it can have it.
    Pinentry {
        id: pinentryService
        onRequested: {
            spotlight.open = false;
            forceQuit.open = false;
        }
    }

    PinPrompt {
        service: pinentryService
    }

    // Administrator passwords for apps (polkit): the shell is the session's
    // polkit agent when the NixOS module says so (Machine.polkitAgent).
    AdminAuth {
        id: adminAuthService
        onRequested: {
            spotlight.open = false;
            forceQuit.open = false;
        }
    }

    AdminPrompt {
        flow: adminAuthService.flow
    }

    SettingsWindow {
        id: settingsWindow
        prefs: preferencesService
        focusState: focusService
        notifications: notificationsService
        dockState: dockStateService
        desktopState: desktopStateService
        autoBrightness: autoBrightnessService
        vpn: vpnService
        printers: printersService
        wifi: wifiService
        bt: btService
        btAgent: btAgentService
    }

    IpcHandler {
        target: "settings"
        // pane: wifi, bluetooth, network, vpn, battery, general, appearance,
        // desktop (or dock), displays, keyboard, trackpad, printers, datetime, language, notifications, sound or privacy; anything
        // else keeps the last pane.
        function open(pane: string): void {
            spotlight.open = false;
            nc.open = false;
            root.closeControlCentres();
            settingsWindow.show(pane);
        }
        function close(): void {
            settingsWindow.visible = false;
        }
    }

    IpcHandler {
        target: "missioncontrol"
        function toggle(): void {
            spotlight.open = false;
            nc.open = false;
            root.closeControlCentres();
            root.ipcMissionControl();
        }
        // Closes it wherever it is open; nothing when it is not.
        function close(): void {
            root.ipcMissionControlClose();
        }
    }

    IpcHandler {
        target: "switcher"
        function next(): void {
            spotlight.open = false;
            nc.open = false;
            switcher.next();
        }
        function prev(): void {
            spotlight.open = false;
            nc.open = false;
            switcher.prev();
        }
        // Cmd let go, as Hyprland saw it (see binds-shared.lua).
        function release(): void {
            switcher.release();
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: scope
            required property var modelData

            // The Control Centre's focus grab is lost while the Notification
            // Centre tears down its exclusive focus, so open it after the slide-out.
            Timer {
                id: ccAfterNc
                property string picker: ""
                interval: Tokens.notifSlideMs + Tokens.ncHandoffMs
                onTriggered: {
                    if (ccAfterNc.picker !== "")
                        cc.openPicker(ccAfterNc.picker);
                    else
                        cc.open = true;
                }
            }

            HotCorners {
                screen: scope.modelData
                prefs: preferencesService
            }

            Wallpaper {
                id: wallpaper
                screen: scope.modelData
                desktopState: desktopStateService
            }

            BarReveal {
                id: barReveal
                screen: scope.modelData
                covered: fullscreenService.on(scope.modelData.name)
            }

            Bar {
                screen: scope.modelData
                covered: barReveal.covered
                revealed: barReveal.revealed
                onRevealReleased: barReveal.release()
                visible: !root.chromeHidden
                controlCentreOpen: cc.open
                focusOn: focusService.on
                caffeineOn: caffeineService.on
                vpn: vpnService
                wifi: wifiService
                bt: btService
                prefs: preferencesService
                recording: screenshotService.recording
                onStopRecordingRequested: screenshotService.stopRecording()
                textDark: wallpaper.barTextDark
                backdrop: wallpaper.barBackdrop
                notificationCentreOpen: nc.open
                onPickerRequested: name => {
                    if (nc.open) {
                        nc.open = false;
                        ccAfterNc.picker = name;
                        ccAfterNc.restart();
                    } else
                        cc.openPicker(name);
                }
                onControlCentreRequested: {
                    if (nc.open) {
                        nc.open = false;
                        ccAfterNc.picker = "";
                        ccAfterNc.restart();
                    } else
                        cc.toggle();
                }
                onNotificationCentreRequested: nc.toggle()
                onAppleMenuRequested: apple.toggle()
            }

            Dock {
                screen: scope.modelData
                visible: !root.chromeHidden
                windows: windowsService
                launcher: launcherService
                dockState: dockStateService
                // Light mode's Dock glass is light: dark ink on it.
                inkDark: wallpaper.dockInkDark || !Tokens.dark
            }

            ControlCentre {
                id: cc
                screen: scope.modelData
                focus: focusService
                nightShift: nightShiftService
                caffeine: caffeineService
                vpn: vpnService
                wifi: wifiService
                bt: btService
                onOpenChanged: root.setCcOpen(scope.modelData.name, cc.open)
                onWifiListShownChanged: root.wifiListShown = root.withScreen(root.wifiListShown, scope.modelData.name, cc.wifiListShown)
                Component.onDestruction: {
                    root.setCcOpen(scope.modelData.name, false);
                    root.wifiListShown = root.withScreen(root.wifiListShown, scope.modelData.name, false);
                }
            }

            Connections {
                target: root
                function onCloseControlCentres() {
                    cc.open = false;
                }
                function onIpcControlCentre(open, picker) {
                    if (!open) {
                        cc.open = false;
                    } else if (picker !== "") {
                        cc.open = true;
                        cc.picker = picker;
                    } else {
                        cc.picker = "";
                        cc.open = true;
                    }
                }
                function onIpcAppleMenu(open) {
                    apple.open = open;
                }
            }

            AppleMenu {
                id: apple
                screen: scope.modelData
            }

            MissionControl {
                id: mission
                screen: scope.modelData
                windows: windowsService
                wallpaperUrl: wallpaper.imageUrl
            }

            Connections {
                target: root
                function onIpcMissionControl() {
                    // qmllint disable missing-property
                    var m = Hyprland.focusedMonitor;
                    // qmllint enable missing-property
                    if (mission.open || (m && m.name === scope.modelData.name))
                        mission.toggle();
                }
                function onIpcMissionControlClose() {
                    mission.dismiss("", false);
                }
            }
        }
    }
}
